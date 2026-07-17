# Methods Note

## Purpose

This project demonstrates how an applied statistical analyst can transform sparse county-age-year mortality counts into a defensible county-period analytical file. The emphasis is on reproducibility, identifier management, zero-versus-missing distinctions, direct standardization, statistical uncertainty, and transparent reporting rules.

## Synthetic data

All county-level inputs are synthetic. The mortality file intentionally omits zero-event cells and includes three common data complications:

1. Four-character county identifiers caused by a lost leading zero
2. A historical source identifier requiring a documented one-to-one crosswalk
3. Records that cannot be assigned to the target county universe

These complications exist to demonstrate validation and reconciliation. They are not based on restricted data.

The committed inputs allow immediate reproduction. The optional generator uses a fixed seed, public standard-population values, and a Poisson count process to create an equivalent synthetic dataset.

## Analytic population

The analysis covers adults age 25 and older in 13 age groups, from ages 25–29 through ages 85 and older.

The resulting measure is an **age-standardized mortality rate among adults age 25 and older**, not the conventional all-ages age-adjusted mortality rate.

## Target geography and FIPS handling

The county reference file defines the target analytic universe. FIPS-like identifiers remain five-character strings throughout the workflow and are never converted to numeric values for grouping or joining.

The cleaning function permits missing values and four-digit strings that require a leading zero, but it rejects nonnumeric characters and values longer than five digits. Source identifiers are then passed through `fips_crosswalk.csv`.

Unknown identifiers cause the workflow to stop unless they receive an explicit crosswalk decision. This prevents silent row loss during joins.

## Coverage and zero counts

A separate county-year file identifies whether mortality surveillance covers each county-year. The workflow creates a complete county-year-age grid within this coverage universe.

- Missing event rows in covered county-years are assigned zero deaths.
- Death counts remain missing in uncovered county-years.
- Records with missing or explicitly excluded FIPS values are counted in the validation output and omitted from county estimates.

This distinction prevents absence from an event file from being interpreted automatically as either zero mortality or missing coverage.

## Pooling periods

The analysis creates two estimates:

- Five-year period: 2015–2019
- Three-year period: 2017–2019

Deaths and age-specific populations are summed across years. The denominators therefore represent accumulated person-years.

A county-period estimate is unavailable when mortality coverage is incomplete for any year in the period or when an age-specific population denominator is missing.

## Crude rate

The overall crude rate is:

$$
R_{\text{crude}}
=
\frac{\sum_i D_i}{\sum_i P_i}
\times 100{,}000
$$

where \(D_i\) and \(P_i\) are deaths and person-years in age group \(i\).

The code calculates the crude rate from total deaths and total person-years. It does not sum unweighted age-specific rates.

## Direct age standardization

Adult weights are calculated reproducibly by renormalizing the included 2000 U.S. standard-population counts:

$$
w_i = \frac{S_i}{\sum_i S_i}
$$

Age-specific rates are:

$$
r_i = \frac{D_i}{P_i} \times 100{,}000
$$

The directly standardized rate is:

$$
R_{\text{standardized}} = \sum_i w_i r_i
$$

The workflow verifies that all analysis age groups match a standard-population value and that the adult weights sum to one within numeric tolerance.

## Approximate uncertainty

Assuming age-specific death counts are approximately Poisson, the standard error is estimated as:

$$
SE(R)
=
100{,}000
\sqrt{
\sum_i
\frac{w_i^2 D_i}{P_i^2}
}
$$

The approximate 95% confidence interval is:

$$
R \pm 1.96 \times SE(R)
$$

The lower confidence limit is bounded at zero. The relative standard error is \(SE(R)/R\) when the standardized rate is positive.

This normal-approximation interval is suitable for a compact programming demonstration, but it is not presented as the only or universally preferred approach for sparse mortality data.

## Suppression and stability

The demonstration uses the following reporting rules:

- Fewer than 10 deaths: suppressed
- 10–19 deaths: use with caution
- Relative standard error greater than 30%: use with caution
- At least 20 deaths and RSE no greater than 30%: stable
- Incomplete coverage or denominator: unavailable

Suppression and statistical stability are stored in separate fields. The `published_rate` field removes suppressed and unavailable estimates but retains estimates labeled use with caution.

These thresholds are project assumptions, not universal reporting standards.

## Validation

The workflow checks:

- Required columns
- Strict five-digit identifier format after cleaning
- Uniqueness of expected keys
- Referential integrity across county files
- Nonnegative integer death counts
- Positive population and standard-population values
- Nonmissing coverage status
- Complete age-group representation
- Standard-weight totals
- Preservation of event totals through harmonization and zero completion
- Explicit treatment of unmatched and excluded identifiers
- Duplicate analytical keys after joins and aggregation

A hand-check fixture in `tests/test_rate_calculations.R` independently verifies the crude-rate, standardized-rate, and standard-error formulas.

## Reproducibility

`run_analysis.R` checks package availability, confirms that execution begins in the repository root, loads dependencies quietly, runs scripts in a documented order, and records `sessionInfo()`.

The analysis uses project-relative paths and does not depend on an existing global environment, credentials, local directory names, live APIs, or manual spreadsheet steps.

## Limitations

- All county-level data are synthetic.
- The uncertainty calculation uses an approximate Poisson method.
- The project does not model spatial dependence.
- The project does not address causal inference.
- The rurality comparison has no substantive interpretation.
- The synthetic crosswalk demonstrates workflow structure rather than an actual historical boundary change.
