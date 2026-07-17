# Reusable validation and rate-calculation functions.

require_columns <- function(data, required, data_name = deparse(substitute(data))) {
  missing_columns <- setdiff(required, names(data))

  if (length(missing_columns) > 0) {
    stop(
      data_name, " is missing required columns: ",
      paste(missing_columns, collapse = ", "),
      call. = FALSE
    )
  }

  invisible(data)
}

standardize_fips <- function(x) {
  x <- stringr::str_trim(as.character(x))
  x[x == ""] <- NA_character_

  invalid_characters <- !is.na(x) & !stringr::str_detect(x, "^[0-9]+$")
  if (any(invalid_characters)) {
    stop(
      "FIPS values must contain digits only. Invalid values: ",
      paste(unique(x[invalid_characters]), collapse = ", "),
      call. = FALSE
    )
  }

  too_long <- !is.na(x) & stringr::str_length(x) > 5
  if (any(too_long)) {
    stop("FIPS values longer than five digits were found.", call. = FALSE)
  }

  stringr::str_pad(x, width = 5, side = "left", pad = "0")
}

validate_fips <- function(x, data_name = "data") {
  invalid <- !is.na(x) & !stringr::str_detect(x, "^[0-9]{5}$")

  if (any(invalid)) {
    stop(data_name, " contains invalid five-digit FIPS values.", call. = FALSE)
  }

  invisible(x)
}

assert_unique_key <- function(data, keys, data_name = deparse(substitute(data))) {
  require_columns(data, keys, data_name)

  duplicates <- data |>
    dplyr::count(dplyr::across(dplyr::all_of(keys)), name = "key_count") |>
    dplyr::filter(.data$key_count > 1)

  if (nrow(duplicates) > 0) {
    stop(
      data_name, " contains duplicate values for key: ",
      paste(keys, collapse = " + "),
      call. = FALSE
    )
  }

  invisible(data)
}

assert_no_missing <- function(x, variable_name = deparse(substitute(x))) {
  if (any(is.na(x))) {
    stop(variable_name, " must not contain missing values.", call. = FALSE)
  }

  invisible(x)
}

assert_nonnegative_integer <- function(x, variable_name = deparse(substitute(x))) {
  invalid <- !is.na(x) & (x < 0 | x != floor(x))

  if (any(invalid)) {
    stop(variable_name, " must contain nonnegative integers.", call. = FALSE)
  }

  invisible(x)
}

assert_values_in <- function(x, valid_values, variable_name = deparse(substitute(x))) {
  unexpected <- setdiff(unique(stats::na.omit(x)), valid_values)

  if (length(unexpected) > 0) {
    stop(
      variable_name, " contains unexpected values: ",
      paste(unexpected, collapse = ", "),
      call. = FALSE
    )
  }

  invisible(x)
}

calculate_county_period_rates <- function(
    county_age_year,
    period_years,
    period_label,
    suppression_threshold = 10,
    caution_count_threshold = 20,
    caution_rse_threshold = 0.30,
    rate_scale = 100000,
    confidence_level = 0.95) {

  required_columns <- c(
    "fips", "county_name", "state_abbr", "rurality", "year",
    "age_group", "covered", "deaths", "population", "adult_weight"
  )
  require_columns(county_age_year, required_columns, "county_age_year")

  period_years <- sort(unique(as.integer(period_years)))
  if (length(period_years) == 0 || any(is.na(period_years))) {
    stop("period_years must contain at least one valid year.", call. = FALSE)
  }

  if (suppression_threshold < 0 || caution_count_threshold < suppression_threshold) {
    stop("Suppression and caution count thresholds are inconsistent.", call. = FALSE)
  }

  if (caution_rse_threshold < 0) {
    stop("The RSE caution threshold must be nonnegative.", call. = FALSE)
  }

  if (confidence_level <= 0 || confidence_level >= 1) {
    stop("confidence_level must be between zero and one.", call. = FALSE)
  }

  period_data <- county_age_year |>
    dplyr::filter(.data$year %in% period_years)

  if (nrow(period_data) == 0) {
    stop("No records were found for period: ", period_label, call. = FALSE)
  }

  expected_years <- length(period_years)
  z_value <- stats::qnorm(1 - (1 - confidence_level) / 2)

  county_age <- period_data |>
    dplyr::group_by(
      .data$fips, .data$county_name, .data$state_abbr,
      .data$rurality, .data$age_group
    ) |>
    dplyr::summarise(
      years_present = dplyr::n_distinct(.data$year),
      coverage_complete = all(.data$covered),
      denominator_complete = all(!is.na(.data$population) & .data$population > 0),
      deaths_observed = sum(.data$deaths, na.rm = TRUE),
      population_observed = sum(.data$population, na.rm = TRUE),
      adult_weight = dplyr::first(.data$adult_weight),
      .groups = "drop"
    ) |>
    dplyr::mutate(
      age_coverage_complete = .data$coverage_complete &
        .data$years_present == expected_years,
      deaths = dplyr::if_else(
        .data$age_coverage_complete,
        .data$deaths_observed,
        NA_real_
      ),
      population = dplyr::if_else(
        .data$age_coverage_complete & .data$denominator_complete,
        .data$population_observed,
        NA_real_
      ),
      age_specific_rate = (.data$deaths / .data$population) * rate_scale,
      weighted_rate = .data$age_specific_rate * .data$adult_weight,
      variance_component = (.data$adult_weight^2) *
        .data$deaths / (.data$population^2)
    )

  county_age |>
    dplyr::group_by(
      .data$fips, .data$county_name, .data$state_abbr, .data$rurality
    ) |>
    dplyr::summarise(
      complete_coverage = all(.data$age_coverage_complete),
      complete_denominator = all(.data$denominator_complete),
      total_deaths_observed = sum(.data$deaths, na.rm = TRUE),
      person_years_observed = sum(.data$population, na.rm = TRUE),
      standardized_rate_observed = sum(.data$weighted_rate, na.rm = TRUE),
      variance_observed = sum(.data$variance_component, na.rm = TRUE),
      .groups = "drop"
    ) |>
    dplyr::mutate(
      period = period_label,
      years_in_period = expected_years,
      estimate_complete = .data$complete_coverage & .data$complete_denominator,
      total_deaths = dplyr::if_else(
        .data$complete_coverage,
        .data$total_deaths_observed,
        NA_real_
      ),
      person_years = dplyr::if_else(
        .data$estimate_complete,
        .data$person_years_observed,
        NA_real_
      ),
      crude_rate = (.data$total_deaths / .data$person_years) * rate_scale,
      age_standardized_rate = dplyr::if_else(
        .data$estimate_complete,
        .data$standardized_rate_observed,
        NA_real_
      ),
      standard_error = dplyr::if_else(
        .data$estimate_complete,
        rate_scale * sqrt(.data$variance_observed),
        NA_real_
      ),
      ci_lower = pmax(
        0,
        .data$age_standardized_rate - z_value * .data$standard_error
      ),
      ci_upper = .data$age_standardized_rate + z_value * .data$standard_error,
      relative_standard_error = dplyr::if_else(
        .data$age_standardized_rate > 0,
        .data$standard_error / .data$age_standardized_rate,
        NA_real_
      ),
      data_status = dplyr::case_when(
        !.data$complete_coverage ~ "Incomplete mortality coverage",
        !.data$complete_denominator ~ "Missing population denominator",
        TRUE ~ "Complete"
      ),
      suppression_status = dplyr::case_when(
        .data$data_status != "Complete" ~ "Unavailable",
        .data$total_deaths < suppression_threshold ~ "Suppressed",
        TRUE ~ "Not suppressed"
      ),
      stability_status = dplyr::case_when(
        .data$data_status != "Complete" ~ "Unavailable",
        .data$total_deaths < suppression_threshold ~ "Suppressed",
        .data$total_deaths < caution_count_threshold ~ "Use with caution",
        .data$relative_standard_error > caution_rse_threshold ~ "Use with caution",
        TRUE ~ "Stable"
      ),
      published_rate = dplyr::if_else(
        .data$suppression_status == "Not suppressed",
        .data$age_standardized_rate,
        NA_real_
      )
    ) |>
    dplyr::select(
      fips, county_name, state_abbr, period, years_in_period, rurality,
      total_deaths, person_years, crude_rate, age_standardized_rate,
      standard_error, ci_lower, ci_upper, relative_standard_error,
      suppression_status, stability_status, published_rate, data_status
    )
}
