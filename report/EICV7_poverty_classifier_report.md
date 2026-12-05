# EICV7 Household Poverty Classifier

## Purpose and scope

This report documents a transparent threshold classifier based on the EICV7 core poverty file. The file contains one record per household, so the function classifies a **household**, not an individual person. `NON_POOR` means the household is above the recorded poverty line; it does not mean “rich.”

This is a deterministic application of the dataset's consumption thresholds, not a trained machine-learning model. It can classify a new household only when January 2024 consumption per adult-equivalent (`sol_jan`) and applicable poverty thresholds are available. It cannot infer poverty from a name, person identifier, or household characteristics alone.

## Variables used

| Variable | Use |
|---|---|
| `sol_jan` | Aggregate consumption per adult-equivalent at January 2024 prices; input to the classifier. |
| `Poverty_line` | Poverty threshold at January 2024 prices; default observed value is `560127`. |
| `Extreme_line` | Extreme-poverty threshold at January 2024 prices; default observed value is `356432`. |
| `poverty` | Existing welfare-category code, used only to validate the derived classification. |
| `weight` | Household sampling weight for weighted summaries; not used to assign an individual household's category. |

`cons1ae` is deliberately not substituted for `sol_jan`: the data README cautions that their definitions may differ. The classifier uses `sol_jan`, whose threshold comparisons reproduce every observed category in the supplied core file.

## Classification rule

| Condition | Function result | Observed `poverty` code |
|---|---|---:|
| `sol_jan < Extreme_line` | `EXTREME_POOR` | 1 |
| `Extreme_line <= sol_jan < Poverty_line` | `POOR` | 2 |
| `sol_jan >= Poverty_line` | `NON_POOR` | 3 |
| `sol_jan` is `NULL` | `UNKNOWN` | Not classified |

The equality boundaries follow the strict `<` comparisons shown above. A caller can pass thresholds explicitly; otherwise, the function defaults to the constant thresholds found in the supplied CSV.

## Validation on the supplied data

The file contains 15,054 household records. The two thresholds are constant across records: poverty line `560127` and extreme line `356432`.

| Derived category | Household records | Share of records | Weighted share using `weight` |
|---|---:|---:|---:|
| `EXTREME_POOR` | 628 | 4.17% | 4.14% |
| `POOR` | 2,953 | 19.62% | 19.25% |
| `NON_POOR` | 11,473 | 76.21% | 76.61% |
| **Total** | **15,054** | **100.00%** | **100.00%** |

Applying the rule to `sol_jan` reproduces the observed `poverty` codes for **15,054 / 15,054** records (zero mismatches): code 1 corresponds to `EXTREME_POOR`, code 2 to `POOR`, and code 3 to `NON_POOR`. This is an in-file consistency check, not an independent out-of-sample accuracy estimate. Confirm the category labels and methodology against the official NISR codebook before publishing results.

## SQL deliverables

- `sql files/01_create_poverty_classifier.sql` creates `EICV7_CLASSIFY_POVERTY`.
- `sql files/02_poverty_analysis.sql` demonstrates a new-input call, previews household classifications, checks agreement with recorded categories, and reports survey-weighted shares by province.

Run the creation script first, then the analysis script, using a connection to the `EICV7` schema after loading the `EICV7_POVERTY` table.

## Limits and next step for proxy prediction

Because `sol_jan` is itself the welfare measure used with the poverty lines, it is appropriate for reproducing the threshold classification but would be **target leakage** in a model intended to predict poverty without consumption data. Such a model would require selecting non-consumption proxy features, checking their code labels and missing values, training and testing with household-aware and preferably cluster-aware validation, and reporting weighted performance. This report does not claim that such a proxy model has been trained.
