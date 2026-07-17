# Generate an equivalent synthetic input dataset.
# This script is optional; run_analysis.R uses the committed CSV inputs.

required_packages <- c("dplyr", "tidyr", "readr", "stringr")
missing_packages <- setdiff(required_packages, rownames(installed.packages()))

if (length(missing_packages) > 0) {
  stop(
    "Install required packages before generating data: ",
    paste(missing_packages, collapse = ", "),
    call. = FALSE
  )
}

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
})

set.seed(20260716)

years <- 2015:2019
age_groups <- c(
  "25-29", "30-34", "35-39", "40-44", "45-49", "50-54",
  "55-59", "60-64", "65-69", "70-74", "75-79", "80-84", "85+"
)

rurality_levels <- c(
  "Metropolitan",
  "Micropolitan",
  "Noncore, metro adjacent",
  "Noncore, not metro adjacent"
)

county_reference <- tidyr::crossing(
  state_fips = c("01", "02", "04", "18"),
  county_index = seq_len(8)
) |>
  mutate(
    fips = paste0(.data$state_fips, sprintf("%03d", 899 + 2 * .data$county_index)),
    county_name = sprintf("Synthetic County %02d", dplyr::row_number()),
    state_abbr = rep(c("XA", "XB", "XC", "XD"), each = 8),
    active_in_target_year = TRUE,
    base_population = round(exp(runif(n(), log(7000), log(230000)))),
    county_effect = rlnorm(n(), meanlog = 0, sdlog = 0.22)
  ) |>
  select(
    fips, county_name, state_fips, state_abbr, active_in_target_year,
    base_population, county_effect
  )

county_rurality <- county_reference |>
  transmute(
    .data$fips,
    rurality_code = rep(1:4, length.out = n()),
    rurality = rurality_levels[.data$rurality_code]
  )

standard_population <- tibble(
  age_group = age_groups,
  standard_population = c(
    17722067, 19511370, 22179956, 22479229, 19805793,
    17224359, 13307234, 10654272, 9409940, 8725574,
    7414559, 4900234, 4259173
  )
)

age_share <- c(
  0.085, 0.087, 0.087, 0.083, 0.079, 0.078, 0.078,
  0.074, 0.067, 0.057, 0.046, 0.035, 0.044
)
age_share <- age_share / sum(age_share)

county_population_age <- tidyr::crossing(
  county_reference |>
    select(fips, base_population),
  year = years,
  age_group = factor(age_groups, levels = age_groups)
) |>
  group_by(.data$fips, .data$year) |>
  mutate(
    age_share = age_share,
    annual_trend = 1 + 0.004 * (.data$year - 2017),
    population = pmax(
      40,
      round(.data$base_population * .data$age_share * .data$annual_trend *
        rlnorm(n(), meanlog = 0, sdlog = 0.025))
    )
  ) |>
  ungroup() |>
  transmute(
    fips,
    year,
    age_group = as.character(.data$age_group),
    population = as.numeric(.data$population)
  )

late_entry <- county_reference$fips[c(4, 11, 18, 25)]
missing_2019 <- county_reference$fips[c(7, 22)]

county_coverage <- tidyr::crossing(
  fips = county_reference$fips,
  year = years
) |>
  mutate(
    covered = !(.data$fips %in% late_entry & .data$year < 2017),
    covered = .data$covered & !(.data$fips %in% missing_2019 & .data$year == 2019)
  )

age_rate <- c(
  "25-29" = 10, "30-34" = 13, "35-39" = 16, "40-44" = 19,
  "45-49" = 22, "50-54" = 25, "55-59" = 27, "60-64" = 26,
  "65-69" = 24, "70-74" = 25, "75-79" = 28, "80-84" = 32,
  "85+" = 38
)

rural_rr <- c(
  "Metropolitan" = 0.88,
  "Micropolitan" = 1.00,
  "Noncore, metro adjacent" = 1.12,
  "Noncore, not metro adjacent" = 1.25
)

year_rr <- c("2015" = 0.96, "2016" = 0.98, "2017" = 1.00, "2018" = 1.03, "2019" = 1.05)

synthetic_mortality_counts <- county_population_age |>
  left_join(
    county_reference |>
      select(fips, county_effect),
    by = "fips"
  ) |>
  left_join(county_rurality, by = "fips") |>
  left_join(county_coverage, by = c("fips", "year")) |>
  filter(.data$covered) |>
  mutate(
    expected_deaths = .data$population * age_rate[.data$age_group] / 100000 *
      rural_rr[.data$rurality] * year_rr[as.character(.data$year)] *
      .data$county_effect,
    deaths = rpois(n(), lambda = .data$expected_deaths),
    source_fips = dplyr::case_when(
      .data$fips == "02901" ~ "02999",
      stringr::str_starts(.data$fips, "01") ~ as.character(as.integer(.data$fips)),
      TRUE ~ .data$fips
    )
  ) |>
  filter(.data$deaths > 0) |>
  select(source_fips, year, age_group, deaths) |>
  bind_rows(
    tibble(source_fips = NA_character_, year = 2018L, age_group = "45-49", deaths = 2L),
    tibble(source_fips = "99998", year = 2019L, age_group = "50-54", deaths = 1L)
  )

fips_crosswalk <- tibble(
  source_fips = c("02999", "99998"),
  target_fips = c("02901", NA_character_),
  action = c("recode", "exclude"),
  include = c(TRUE, FALSE),
  note = c(
    "Synthetic historical identifier recoded to the target geography.",
    "Synthetic out-of-scope geography included to demonstrate audited exclusion."
  )
)

dir.create("data/reference", recursive = TRUE, showWarnings = FALSE)
dir.create("data/synthetic", recursive = TRUE, showWarnings = FALSE)
dir.create("data/documentation", recursive = TRUE, showWarnings = FALSE)

write_csv(
  county_reference |>
    select(-base_population, -county_effect),
  "data/reference/county_reference.csv"
)
write_csv(county_rurality, "data/reference/county_rurality.csv")
write_csv(standard_population, "data/reference/standard_population.csv")
write_csv(county_population_age, "data/reference/county_population_age.csv")
write_csv(county_coverage, "data/synthetic/county_coverage.csv")
write_csv(synthetic_mortality_counts, "data/synthetic/synthetic_mortality_counts.csv")
write_csv(fips_crosswalk, "data/documentation/fips_crosswalk.csv")

message("Synthetic inputs regenerated.")
