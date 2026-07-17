# Import, clean, harmonize, validate, and complete county-age-year data.

county_reference <- readr::read_csv(
  "data/reference/county_reference.csv",
  col_types = readr::cols(
    fips = readr::col_character(),
    county_name = readr::col_character(),
    state_fips = readr::col_character(),
    state_abbr = readr::col_character(),
    active_in_target_year = readr::col_logical()
  )
)

county_rurality <- readr::read_csv(
  "data/reference/county_rurality.csv",
  col_types = readr::cols(
    fips = readr::col_character(),
    rurality_code = readr::col_integer(),
    rurality = readr::col_character()
  )
)

county_population_age <- readr::read_csv(
  "data/reference/county_population_age.csv",
  col_types = readr::cols(
    fips = readr::col_character(),
    year = readr::col_integer(),
    age_group = readr::col_character(),
    population = readr::col_double()
  )
)

standard_population <- readr::read_csv(
  "data/reference/standard_population.csv",
  col_types = readr::cols(
    age_group = readr::col_character(),
    standard_population = readr::col_double()
  )
)

county_coverage <- readr::read_csv(
  "data/synthetic/county_coverage.csv",
  col_types = readr::cols(
    fips = readr::col_character(),
    year = readr::col_integer(),
    covered = readr::col_logical()
  )
)

mortality_raw <- readr::read_csv(
  "data/synthetic/synthetic_mortality_counts.csv",
  col_types = readr::cols(
    source_fips = readr::col_character(),
    year = readr::col_integer(),
    age_group = readr::col_character(),
    deaths = readr::col_double()
  )
)

fips_crosswalk <- readr::read_csv(
  "data/documentation/fips_crosswalk.csv",
  col_types = readr::cols(
    source_fips = readr::col_character(),
    target_fips = readr::col_character(),
    action = readr::col_character(),
    include = readr::col_logical(),
    note = readr::col_character()
  )
)

require_columns(
  county_reference,
  c("fips", "county_name", "state_fips", "state_abbr", "active_in_target_year"),
  "county_reference"
)
require_columns(
  county_rurality,
  c("fips", "rurality_code", "rurality"),
  "county_rurality"
)
require_columns(
  county_population_age,
  c("fips", "year", "age_group", "population"),
  "county_population_age"
)
require_columns(
  county_coverage,
  c("fips", "year", "covered"),
  "county_coverage"
)
require_columns(
  mortality_raw,
  c("source_fips", "year", "age_group", "deaths"),
  "mortality_raw"
)
require_columns(
  standard_population,
  c("age_group", "standard_population"),
  "standard_population"
)
require_columns(
  fips_crosswalk,
  c("source_fips", "target_fips", "action", "include", "note"),
  "fips_crosswalk"
)

county_reference <- county_reference |>
  mutate(
    fips = standardize_fips(.data$fips),
    state_fips = stringr::str_pad(.data$state_fips, 2, pad = "0")
  ) |>
  filter(.data$active_in_target_year)

county_rurality <- county_rurality |>
  mutate(fips = standardize_fips(.data$fips))

county_population_age <- county_population_age |>
  mutate(fips = standardize_fips(.data$fips))

county_coverage <- county_coverage |>
  mutate(fips = standardize_fips(.data$fips))

fips_crosswalk <- fips_crosswalk |>
  mutate(
    source_fips = standardize_fips(.data$source_fips),
    target_fips = standardize_fips(.data$target_fips)
  )

mortality_raw <- mortality_raw |>
  mutate(
    source_fips_clean = standardize_fips(.data$source_fips),
    deaths = as.numeric(.data$deaths)
  )

validate_fips(county_reference$fips, "county_reference")
validate_fips(county_rurality$fips, "county_rurality")
validate_fips(county_population_age$fips, "county_population_age")
validate_fips(county_coverage$fips, "county_coverage")
validate_fips(fips_crosswalk$source_fips, "fips_crosswalk$source_fips")
validate_fips(fips_crosswalk$target_fips, "fips_crosswalk$target_fips")

assert_unique_key(county_reference, "fips", "county_reference")
assert_unique_key(county_rurality, "fips", "county_rurality")
assert_unique_key(
  county_population_age,
  c("fips", "year", "age_group"),
  "county_population_age"
)
assert_unique_key(county_coverage, c("fips", "year"), "county_coverage")
assert_unique_key(standard_population, "age_group", "standard_population")
assert_unique_key(fips_crosswalk, "source_fips", "fips_crosswalk")
assert_nonnegative_integer(mortality_raw$deaths, "mortality_raw$deaths")
assert_no_missing(county_reference$fips, "county_reference$fips")
assert_no_missing(county_reference$county_name, "county_reference$county_name")
assert_no_missing(county_reference$state_fips, "county_reference$state_fips")
assert_no_missing(county_reference$state_abbr, "county_reference$state_abbr")
assert_no_missing(county_rurality$fips, "county_rurality$fips")
assert_no_missing(county_rurality$rurality, "county_rurality$rurality")
assert_no_missing(county_population_age$fips, "county_population_age$fips")
assert_no_missing(county_population_age$year, "county_population_age$year")
assert_no_missing(county_population_age$age_group, "county_population_age$age_group")
assert_no_missing(county_coverage$fips, "county_coverage$fips")
assert_no_missing(county_coverage$year, "county_coverage$year")
assert_no_missing(standard_population$age_group, "standard_population$age_group")
assert_no_missing(fips_crosswalk$source_fips, "fips_crosswalk$source_fips")
assert_no_missing(fips_crosswalk$action, "fips_crosswalk$action")
assert_no_missing(fips_crosswalk$include, "fips_crosswalk$include")

if (any(is.na(county_coverage$covered))) {
  stop("County coverage status must be nonmissing.", call. = FALSE)
}

if (any(county_population_age$population <= 0 | is.na(county_population_age$population))) {
  stop("Population denominators must be positive and nonmissing.", call. = FALSE)
}

if (any(standard_population$standard_population <= 0 | is.na(standard_population$standard_population))) {
  stop("Standard-population counts must be positive and nonmissing.", call. = FALSE)
}

if (any(county_reference$state_fips != stringr::str_sub(county_reference$fips, 1, 2))) {
  stop("County and state FIPS values are inconsistent.", call. = FALSE)
}

assert_values_in(
  county_rurality$fips,
  county_reference$fips,
  "county_rurality$fips"
)
assert_values_in(
  county_population_age$fips,
  county_reference$fips,
  "county_population_age$fips"
)
assert_values_in(
  county_coverage$fips,
  county_reference$fips,
  "county_coverage$fips"
)

missing_rurality_fips <- setdiff(county_reference$fips, county_rurality$fips)
if (length(missing_rurality_fips) > 0) {
  stop(
    "County rurality data are missing target FIPS values: ",
    paste(missing_rurality_fips, collapse = ", "),
    call. = FALSE
  )
}

missing_coverage_fips <- setdiff(county_reference$fips, county_coverage$fips)
if (length(missing_coverage_fips) > 0) {
  stop(
    "County coverage data are missing target FIPS values: ",
    paste(missing_coverage_fips, collapse = ", "),
    call. = FALSE
  )
}

assert_values_in(
  fips_crosswalk$action,
  c("recode", "exclude"),
  "fips_crosswalk$action"
)

if (any(fips_crosswalk$include & is.na(fips_crosswalk$target_fips))) {
  stop("Included crosswalk records require a target FIPS.", call. = FALSE)
}

included_crosswalk_targets <- fips_crosswalk |>
  filter(.data$include) |>
  pull(target_fips)
assert_values_in(
  included_crosswalk_targets,
  county_reference$fips,
  "included fips_crosswalk targets"
)

analysis_age_groups <- standard_population$age_group
analysis_years <- sort(unique(county_coverage$year))

assert_values_in(
  county_population_age$age_group,
  analysis_age_groups,
  "county_population_age$age_group"
)
assert_values_in(
  county_population_age$year,
  analysis_years,
  "county_population_age$year"
)
assert_values_in(
  mortality_raw$age_group,
  analysis_age_groups,
  "mortality_raw$age_group"
)
assert_values_in(
  mortality_raw$year,
  analysis_years,
  "mortality_raw$year"
)

age_weights <- standard_population |>
  mutate(adult_weight = .data$standard_population / sum(.data$standard_population))

if (abs(sum(age_weights$adult_weight) - 1) > 1e-10) {
  stop("Adult standard-population weights do not sum to one.", call. = FALSE)
}

# Apply explicit crosswalk decisions before joining to the target county universe.
mortality_harmonized <- mortality_raw |>
  left_join(
    fips_crosswalk,
    by = c("source_fips_clean" = "source_fips")
  ) |>
  mutate(
    include = dplyr::coalesce(.data$include, TRUE),
    fips = dplyr::coalesce(.data$target_fips, .data$source_fips_clean),
    exclusion_reason = case_when(
      is.na(.data$source_fips_clean) ~ "Missing FIPS",
      !.data$include ~ "Crosswalk exclusion",
      !.data$fips %in% county_reference$fips ~ "Unmatched FIPS",
      TRUE ~ "Included"
    )
  )

unknown_fips <- mortality_harmonized |>
  filter(.data$exclusion_reason == "Unmatched FIPS") |>
  distinct(.data$fips)

if (nrow(unknown_fips) > 0) {
  stop(
    "Unmatched source FIPS values require an explicit crosswalk decision: ",
    paste(unknown_fips$fips, collapse = ", "),
    call. = FALSE
  )
}

excluded_mortality <- mortality_harmonized |>
  filter(.data$exclusion_reason != "Included")

mortality_counts <- mortality_harmonized |>
  filter(.data$exclusion_reason == "Included") |>
  group_by(.data$fips, .data$year, .data$age_group) |>
  summarise(deaths = sum(.data$deaths), .groups = "drop")

assert_unique_key(
  mortality_counts,
  c("fips", "year", "age_group"),
  "mortality_counts"
)

raw_included_total <- mortality_harmonized |>
  filter(.data$exclusion_reason == "Included") |>
  summarise(total = sum(.data$deaths)) |>
  pull(total)

if (sum(mortality_counts$deaths) != raw_included_total) {
  stop("Death totals changed during geographic harmonization.", call. = FALSE)
}

# Complete county-year-age cells only within the documented coverage universe.
county_age_year <- county_coverage |>
  left_join(
    county_reference |>
      select(fips, county_name, state_abbr),
    by = "fips"
  ) |>
  left_join(county_rurality, by = "fips") |>
  tidyr::crossing(age_group = analysis_age_groups) |>
  left_join(mortality_counts, by = c("fips", "year", "age_group")) |>
  mutate(
    deaths = case_when(
      .data$covered & is.na(.data$deaths) ~ 0,
      !.data$covered ~ NA_real_,
      TRUE ~ .data$deaths
    )
  ) |>
  left_join(
    county_population_age,
    by = c("fips", "year", "age_group")
  ) |>
  left_join(
    age_weights |>
      select(age_group, adult_weight),
    by = "age_group"
  )

assert_unique_key(
  county_age_year,
  c("fips", "year", "age_group"),
  "county_age_year"
)

expected_age_groups <- length(analysis_age_groups)
invalid_age_counts <- county_age_year |>
  count(.data$fips, .data$year, name = "age_group_count") |>
  filter(.data$age_group_count != expected_age_groups)

if (nrow(invalid_age_counts) > 0) {
  stop("Some county-years do not contain all expected age groups.", call. = FALSE)
}

if (any(is.na(county_age_year$county_name)) || any(is.na(county_age_year$rurality))) {
  stop("County-reference or rurality joins produced unmatched records.", call. = FALSE)
}

if (any(is.na(county_age_year$adult_weight))) {
  stop("Standard-population weights did not match all age groups.", call. = FALSE)
}

completed_total <- county_age_year |>
  summarise(total = sum(.data$deaths, na.rm = TRUE)) |>
  pull(total)

if (completed_total != sum(mortality_counts$deaths)) {
  stop("Completing zero-event cells changed the total death count.", call. = FALSE)
}
