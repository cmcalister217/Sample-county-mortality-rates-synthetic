# Pool county-age-year records and calculate county-period rates.

analysis_periods <- list(
  "2015-2019" = 2015:2019,
  "2017-2019" = 2017:2019
)

reporting_rules <- list(
  suppression_threshold = 10,
  caution_count_threshold = 20,
  caution_rse_threshold = 0.30
)

county_mortality_rates <- purrr::imap_dfr(
  analysis_periods,
  ~ calculate_county_period_rates(
    county_age_year = county_age_year,
    period_years = .x,
    period_label = .y,
    suppression_threshold = reporting_rules$suppression_threshold,
    caution_count_threshold = reporting_rules$caution_count_threshold,
    caution_rse_threshold = reporting_rules$caution_rse_threshold
  )
) |>
  arrange(.data$fips, .data$period)

assert_unique_key(
  county_mortality_rates,
  c("fips", "period"),
  "county_mortality_rates"
)

if (any(county_mortality_rates$ci_lower < 0, na.rm = TRUE)) {
  stop("Confidence-interval lower bounds must not be negative.", call. = FALSE)
}

valid_stability_labels <- c(
  "Stable", "Use with caution", "Suppressed", "Unavailable"
)
assert_values_in(
  county_mortality_rates$stability_status,
  valid_stability_labels,
  "county_mortality_rates$stability_status"
)

dir.create("output/data", recursive = TRUE, showWarnings = FALSE)
readr::write_csv(
  county_mortality_rates,
  "output/data/county_mortality_rates.csv",
  na = ""
)
