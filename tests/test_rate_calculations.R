# Minimal hand-checks for the core rate formulas.

required_packages <- c("dplyr", "stringr")
missing_packages <- setdiff(required_packages, rownames(installed.packages()))

if (length(missing_packages) > 0) {
  stop("Install dplyr and stringr before running this test.", call. = FALSE)
}

suppressPackageStartupMessages({
  library(dplyr)
  library(stringr)
})

source("R/functions.R")

fixture <- tibble(
  fips = rep("01901", 4),
  county_name = rep("Test County", 4),
  state_abbr = rep("XA", 4),
  rurality = rep("Metropolitan", 4),
  year = rep(2019L, 4),
  age_group = c("25-29", "30-34", "35-39", "40-44"),
  covered = rep(TRUE, 4),
  deaths = c(1, 2, 3, 4),
  population = c(10000, 20000, 30000, 40000),
  adult_weight = rep(0.25, 4)
)

result <- calculate_county_period_rates(
  county_age_year = fixture,
  period_years = 2019L,
  period_label = "2019",
  suppression_threshold = 0,
  caution_count_threshold = 0,
  caution_rse_threshold = Inf
)

expected_crude <- sum(fixture$deaths) / sum(fixture$population) * 100000
expected_standardized <- sum(
  (fixture$deaths / fixture$population * 100000) * fixture$adult_weight
)
expected_se <- 100000 * sqrt(sum(
  fixture$adult_weight^2 * fixture$deaths / fixture$population^2
))

stopifnot(
  isTRUE(all.equal(result$crude_rate, expected_crude, tolerance = 1e-10)),
  isTRUE(all.equal(
    result$age_standardized_rate,
    expected_standardized,
    tolerance = 1e-10
  )),
  isTRUE(all.equal(result$standard_error, expected_se, tolerance = 1e-10)),
  result$data_status == "Complete"
)

message("All rate-calculation checks passed.")
