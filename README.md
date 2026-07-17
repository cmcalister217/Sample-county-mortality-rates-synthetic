# Constructing Stable County Mortality Rates in R

A compact statistical programming sample demonstrating how to construct defensible county-level mortality estimates from sparse, multi-year data.

The project emphasizes the work that often determines whether an applied analysis can be trusted: identifier validation, geographic harmonization, zero-versus-missing distinctions, population denominators, direct age standardization, uncertainty, suppression, and reproducible output generation.

## Reviewer quick start

Run the complete workflow from the repository root:

```bash
Rscript run_analysis.R
```

Expected console message:

```text
Analysis complete. Review the output/ directory.
```

Then review these files:

1. [`R/functions.R`](R/functions.R) — validation and rate-calculation functions
2. [`R/01_prepare_data.R`](R/01_prepare_data.R) — FIPS cleaning, crosswalk decisions, joins, and zero-cell completion
3. [`R/02_calculate_rates.R`](R/02_calculate_rates.R) — three- and five-year pooled estimates
4. [`R/03_create_outputs.R`](R/03_create_outputs.R) — audit summaries, descriptive results, and figures
5. [`METHODS.md`](METHODS.md) — assumptions, formulas, reporting rules, and limitations

The main workflow is intentionally small enough to inspect without navigating a package or production-scale codebase.

## Analytical question

> How does the length of the pooling period affect the availability and statistical stability of county-level mortality estimates?

The workflow compares a five-year period (2015–2019) with a three-year period (2017–2019). A secondary descriptive comparison examines estimate stability across four synthetic rurality categories.

## What the code demonstrates

- Project-relative, reproducible R execution
- Strict validation of five-digit county FIPS codes
- An explicit crosswalk for geographic identifier changes
- Audited exclusions rather than silent row loss
- Separation of true zero-event cells from unavailable surveillance data
- County-age-year population denominator joins
- Pooled crude and directly age-standardized rates for adults age 25+
- Approximate standard errors, confidence intervals, and relative standard errors
- Separate suppression and statistical-stability classifications
- Automated analytical files, audit tables, figures, and session information

## Synthetic output snapshot

The committed inputs contain 32 synthetic counties. After audited exclusions, the workflow retains 2,207 synthetic deaths and produces 64 county-period records.

- 43 estimates are classified as stable.
- 7 are classified as use with caution.
- 6 are suppressed.
- 8 are unavailable because of incomplete coverage.

These values demonstrate workflow behavior only and have no empirical interpretation. The complete audit is written to [`output/tables/validation_summary.csv`](output/tables/validation_summary.csv).

## Selected outputs

### Three-year versus five-year estimates

![Scatterplot comparing synthetic county mortality rates across pooling periods](output/figures/rate_comparison.png)

The plotted values follow the project’s publication rules: suppressed and unavailable estimates are excluded, while estimates requiring caution are identified separately.

### Stability by rurality and pooling period

![Synthetic estimate stability by rurality and pooling period](output/figures/stability_by_rurality.png)

Because all county outcomes and classifications are synthetic, differences across groups should not be interpreted substantively.

## Data disclosure statement

**All mortality counts, county names, county populations, county identifiers, coverage patterns, and rurality classifications in this repository are synthetic.** They do not contain and were not calculated from restricted-use CDC or NVDRS data.

The standard-population values are included only to demonstrate direct standardization. The project does not reproduce dissertation findings or estimate mortality in any actual place.

## Repository structure

```text
county-mortality-rates/
├── README.md
├── METHODS.md
├── run_analysis.R
├── R/
│   ├── functions.R
│   ├── 00_generate_synthetic_data.R
│   ├── 01_prepare_data.R
│   ├── 02_calculate_rates.R
│   └── 03_create_outputs.R
├── data/
│   ├── reference/
│   ├── synthetic/
│   └── documentation/
├── output/
│   ├── data/
│   ├── tables/
│   └── figures/
└── tests/
    └── test_rate_calculations.R
```

## Requirements

Install the required packages once:

```r
install.packages(c(
  "dplyr", "tidyr", "readr", "stringr", "ggplot2", "purrr"
))
```

The scripts do not install packages automatically, use credentials, or contain hard-coded local paths.

## Reproducing the analysis

Run either:

```bash
Rscript run_analysis.R
```

or, from the repository root in RStudio:

```r
source("run_analysis.R")
```

The workflow recreates:

- `output/data/county_mortality_rates.csv`
- `output/tables/validation_summary.csv`
- `output/tables/stability_by_rurality_period.csv`
- `output/figures/rate_comparison.png`
- `output/figures/stability_by_rurality.png`
- `output/OUTPUT_SNAPSHOT.md`
- `output/session-info.txt`

Run the hand-calculation checks separately:

```bash
Rscript tests/test_rate_calculations.R
```

## Synthetic-data generator

[`R/00_generate_synthetic_data.R`](R/00_generate_synthetic_data.R) documents how equivalent synthetic inputs are generated with a fixed random seed. The generated CSV files are committed so a reviewer can run the main workflow immediately.

Running the generator replaces the synthetic inputs and should be followed by another run of `run_analysis.R`.

## Design choices

This sample favors transparent applied analysis over software-package architecture. It uses a restrained set of functions, explicit join keys, readable intermediate objects, and checks that stop execution when consequential assumptions fail.

See [`METHODS.md`](METHODS.md) for the formulas, reporting thresholds, and limitations.
