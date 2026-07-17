# Create validation summaries, descriptive tables, and figures.

dir.create("output/tables", recursive = TRUE, showWarnings = FALSE)
dir.create("output/figures", recursive = TRUE, showWarnings = FALSE)

excluded_by_reason <- excluded_mortality |>
  group_by(.data$exclusion_reason) |>
  summarise(deaths = sum(.data$deaths), .groups = "drop")

lookup_excluded <- function(reason) {
  value <- excluded_by_reason |>
    filter(.data$exclusion_reason == reason) |>
    pull(deaths)

  if (length(value) == 0) 0 else value
}

count_complete_coverage <- function(data, years) {
  data |>
    filter(.data$year %in% years) |>
    group_by(.data$fips) |>
    summarise(
      years_present = n_distinct(.data$year),
      all_covered = all(.data$covered),
      .groups = "drop"
    ) |>
    mutate(complete = .data$all_covered & .data$years_present == length(years)) |>
    summarise(value = sum(.data$complete)) |>
    pull(value)
}

validation_summary <- tibble::tribble(
  ~metric, ~value,
  "Raw synthetic deaths", sum(mortality_raw$deaths),
  "Deaths excluded: missing FIPS", lookup_excluded("Missing FIPS"),
  "Deaths excluded: crosswalk exclusion", lookup_excluded("Crosswalk exclusion"),
  "Deaths retained after cleaning", sum(mortality_counts$deaths),
  "Target counties", n_distinct(county_reference$fips),
  "Covered zero-event cells completed",
    sum(county_age_year$covered & county_age_year$deaths == 0),
  "Counties with complete five-year coverage",
    count_complete_coverage(county_coverage, 2015:2019),
  "Counties with complete three-year coverage",
    count_complete_coverage(county_coverage, 2017:2019),
  "Suppressed county-period estimates",
    sum(county_mortality_rates$stability_status == "Suppressed"),
  "Use-with-caution county-period estimates",
    sum(county_mortality_rates$stability_status == "Use with caution"),
  "Stable county-period estimates",
    sum(county_mortality_rates$stability_status == "Stable"),
  "Unavailable county-period estimates",
    sum(county_mortality_rates$stability_status == "Unavailable")
)

readr::write_csv(
  validation_summary,
  "output/tables/validation_summary.csv"
)

median_or_na <- function(x) {
  if (all(is.na(x))) NA_real_ else stats::median(x, na.rm = TRUE)
}

rurality_order <- c(
  "Metropolitan",
  "Micropolitan",
  "Noncore, metro adjacent",
  "Noncore, not metro adjacent"
)

stability_by_rurality_period <- county_mortality_rates |>
  mutate(
    rurality = factor(.data$rurality, levels = rurality_order),
    period = factor(.data$period, levels = names(analysis_periods))
  ) |>
  group_by(.data$rurality, .data$period) |>
  summarise(
    counties = n_distinct(.data$fips),
    median_deaths = median_or_na(.data$total_deaths),
    median_age_standardized_rate = median_or_na(.data$age_standardized_rate),
    percent_suppressed = mean(.data$stability_status == "Suppressed") * 100,
    percent_use_with_caution = mean(
      .data$stability_status == "Use with caution"
    ) * 100,
    percent_stable = mean(.data$stability_status == "Stable") * 100,
    percent_unavailable = mean(.data$stability_status == "Unavailable") * 100,
    .groups = "drop"
  )

readr::write_csv(
  stability_by_rurality_period,
  "output/tables/stability_by_rurality_period.csv"
)

# Use publication-ready rates so suppressed and unavailable estimates do not
# appear in the comparison figure.
rate_comparison <- county_mortality_rates |>
  select(fips, county_name, period, published_rate, stability_status) |>
  tidyr::pivot_wider(
    names_from = period,
    values_from = c(published_rate, stability_status),
    names_sep = "__"
  ) |>
  rename(
    five_year_rate = `published_rate__2015-2019`,
    three_year_rate = `published_rate__2017-2019`,
    five_year_status = `stability_status__2015-2019`,
    three_year_status = `stability_status__2017-2019`
  ) |>
  filter(!is.na(.data$five_year_rate), !is.na(.data$three_year_rate)) |>
  mutate(
    comparison_status = if_else(
      .data$five_year_status == "Stable" & .data$three_year_status == "Stable",
      "Both estimates stable",
      "At least one estimate cautioned"
    )
  )

rate_figure <- ggplot(
  rate_comparison,
  aes(
    x = .data$five_year_rate,
    y = .data$three_year_rate,
    shape = .data$comparison_status
  )
) +
  geom_point(size = 2.4, alpha = 0.80) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  coord_equal() +
  labs(
    title = "County mortality rates by pooling period",
    subtitle = "Shorter pooling periods produce more variable small-area estimates",
    x = "Five-year age-standardized rate (2015-2019)",
    y = "Three-year age-standardized rate (2017-2019)",
    shape = "Estimate status",
    caption = paste(
      "All county-level data are synthetic. Rates are per 100,000 adults age 25+.",
      "Suppressed and unavailable estimates are excluded."
    )
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "bottom")

ggsave(
  "output/figures/rate_comparison.png",
  plot = rate_figure,
  width = 7.4,
  height = 6.4,
  dpi = 180
)

stability_figure <- ggplot(
  stability_by_rurality_period,
  aes(
    x = .data$rurality,
    y = .data$percent_stable,
    group = .data$period,
    shape = .data$period,
    linetype = .data$period
  )
) +
  geom_line() +
  geom_point(size = 3) +
  scale_y_continuous(
    limits = c(0, 100),
    breaks = seq(0, 100, 20),
    labels = function(x) paste0(x, "%")
  ) +
  labs(
    title = "Estimate stability by rurality and pooling period",
    subtitle = "Percentage of all counties in each synthetic rurality category",
    x = NULL,
    y = "Counties classified as stable",
    shape = "Pooling period",
    linetype = "Pooling period",
    caption = "All county-level data and classifications are synthetic."
  ) +
  theme_minimal(base_size = 11) +
  theme(
    axis.text.x = element_text(angle = 20, hjust = 1),
    legend.position = "bottom"
  )

ggsave(
  "output/figures/stability_by_rurality.png",
  plot = stability_figure,
  width = 9,
  height = 5.5,
  dpi = 180
)

snapshot_lines <- c(
  "# Output Snapshot",
  "",
  "Generated by the R workflow from the committed synthetic inputs.",
  "",
  paste0("- Synthetic target counties: ", n_distinct(county_reference$fips)),
  paste0("- Raw synthetic deaths: ", sum(mortality_raw$deaths)),
  paste0("- Retained deaths after audited exclusions: ", sum(mortality_counts$deaths)),
  paste0(
    "- Complete five-year county coverage: ",
    count_complete_coverage(county_coverage, 2015:2019)
  ),
  paste0(
    "- Complete three-year county coverage: ",
    count_complete_coverage(county_coverage, 2017:2019)
  ),
  paste0(
    "- Stable county-period estimates: ",
    sum(county_mortality_rates$stability_status == "Stable")
  ),
  paste0(
    "- Use-with-caution county-period estimates: ",
    sum(county_mortality_rates$stability_status == "Use with caution")
  ),
  paste0(
    "- Suppressed county-period estimates: ",
    sum(county_mortality_rates$stability_status == "Suppressed")
  ),
  paste0(
    "- Unavailable county-period estimates: ",
    sum(county_mortality_rates$stability_status == "Unavailable")
  ),
  "",
  "All values are synthetic and have no empirical interpretation."
)

writeLines(snapshot_lines, "output/OUTPUT_SNAPSHOT.md")
