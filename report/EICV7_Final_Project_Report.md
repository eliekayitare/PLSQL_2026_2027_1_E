# EICV7 Rwanda Household Poverty Analysis

## Final Project Report

**Report date:** 10 December 2026
**Project focus:** EICV7 household data loading, Oracle analysis, prediction prototypes, and an aggregate Gemini assistant.

> **Evidence note:** The local CSV inspection and poverty-classifier recomputation can be reproduced from the supplied files. Saved Notebook 04 output shows the `AI_READER` connection in `XEPDB1` and approved-view discovery. The project owner also reports a successful view-count query and Gemini test. The screenshots do not document the five reporting views, prediction evaluation, or database object checks. Notebook 05 uses hard-coded chart values without source calculations, so those figures cannot be independently verified from the notebook.

## Executive summary

The project combines a Python CSV loader, Oracle SQL and PL/SQL, Jupyter notebooks, and a Gemini-powered assistant for aggregate questions about EICV7. It has separate raw-table and normalized-table workflows. The assistant is designed to query a restricted view over the raw household poverty table; the normalized schema supports data validation, role-checked reports, and prediction prototypes.

The local CSV inspection confirmed four extracts with 15,054 household-poverty rows, 15,054 household-characteristics rows, 62,110 person rows, and 225,810 service-access rows. A separate read-only recomputation from the poverty CSV reproduced the threshold-classifier summary and found no disagreement with the project's stated category mapping. That is an in-file consistency check, not out-of-sample predictive accuracy and not authoritative confirmation of the official value labels.

The repository defines five unweighted SQL report views and a prediction evaluation view that calculates accuracy, precision, and recall. No saved query results are available for those views or the evaluation. The report records the chart findings as supplied sample results, but their hard-coded values cannot be independently checked against the data or SQL outputs.

## 1. Introduction and background

The project uses the Rwanda Integrated Household Living Conditions Survey (EICV7), a cross-sectional survey conducted from October 2023 to October 2024 by the National Institute of Statistics of Rwanda (NISR). The supplied dataset documentation identifies the public-use DDI as `RWA-NISR-EICV7-2023-2024-v01` and describes household and person records, survey weights, and the sample design.

The analysis focuses on household welfare categories and characteristics such as household size, education, water source, and electricity. The dataset README is the project's local reference for variable definitions and methodological cautions: [README_EICV7_Poverty_Analysis.md](../README_EICV7_Poverty_Analysis.md). The software and implementation overview is in [README.md](../README.md).

## 2. Problem statement

Survey extracts are stored in multiple files with different units of observation. The project addresses the practical need to load and organize these files, validate selected household and person attributes, produce descriptive summaries, and explore whether household characteristics can support simple poverty-prediction approaches. It also provides an interactive way to ask aggregate questions of an approved Oracle view.

This is an analytical and educational system, not a household eligibility or policy-decision system. A formal stakeholder-validated problem statement, intended user specification, and acceptance criteria were not found in the project files. These should be added if required by the submission rubric.

## 3. Project objectives

The implemented objectives are to:

1. Inspect and load the four supplied CSV extracts into raw Oracle tables.
2. Provide normalized household, poverty, person, service, lookup, security, audit, reject, prediction, and alert structures.
3. Apply documented validations and record rejected normalized-load rows.
4. Define SQL views and procedures for household poverty and living-condition summaries.
5. Implement a threshold poverty classifier and two proxy prediction approaches.
6. Provide charts and a Gemini assistant for aggregate, read-only questions.

The repository does not include formal quantitative acceptance criteria for all objectives. In particular, it does not contain saved prediction metric outputs or source-linked chart calculations.

## 4. System requirements and technologies

The project uses:

- Oracle Database with SQL and PL/SQL; Oracle SQL Developer is used for database scripts and screenshots.
- Python and `python-oracledb` for CSV-to-Oracle ingestion.
- pandas for notebook data tables, matplotlib for charts, and scikit-learn as a listed dependency.
- Jupyter Notebook in VS Code, with `ipykernel` and `ipywidgets`.
- Google's `google-genai` SDK for Gemini interactions.
- Git and GitHub for version control.

The package requirements are listed in [requirements.txt](../requirements.txt). The notebook reads Oracle and Gemini settings from process environment variables or the project-root `.env` file. No credentials or API keys are included in this report.

The exact Oracle release, database/PDB configuration, installed package versions, machine requirements, and Gemini model used for the captured database screenshots are not recorded here. They should be included if required for reproducibility.

## 5. Dataset and data processing

### 5.1 Included extracts

The following row counts and column counts were returned by the loader's local `--inspect` mode. This mode validates and profiles the CSVs without connecting to Oracle; it does not prove that the corresponding Oracle tables were loaded.

| Supplied CSV | Observation unit | Raw table mapping | Rows inspected | Columns |
|---|---|---|---:|---:|
| `CS_EICV7_poverty_file.csv` | Household | `EICV7_POVERTY` | 15,054 | 32 |
| `CS_S01_S5_S7_Household.csv` | Household | `EICV7_HOUSEHOLD` | 15,054 | 112 |
| `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.csv` | Person | `EICV7_PERSON` | 62,110 | 157 |
| `CS_S5F_access_to_services.csv` | Household service-access record | `EICV7_SERVICES` | 225,810 | 22 |

The inspection inferred numeric columns for the first three files and 21 numeric plus one text column for the service-access extract. The DDI describes additional survey modules, but they are not among these four local CSV files.

### 5.2 Loading and transformation

[transform.py](../transform.py) scans CSV headers and records, validates Oracle-compatible identifiers, duplicate column names, row widths, numeric values, and string lengths. It creates staging tables with a generated `SOURCE_ROW`, inserts batches, promotes completed staging tables, creates an `HHID` index where applicable, and updates `EICV7_LOAD_AUDIT`. Blank values are mapped to `NULL`. It does not recode survey meanings, join extracts, or perform the semantic cleaning described in the cleaning-decision report.

The second-stage PL/SQL loader is [03_load_package.sql](../sql/03_load_package.sql). It validates selected raw inputs against normalized lookups and constraints, loads normalized records, and stores rejected rows in `LOAD_REJECT`. The [cleaning-decision report](cleaning_decisions.md) documents age, household-size, poverty-code, education, sex, water, and lighting decisions. The implementation and the report should be read together: Python ingestion is structural, while the package performs the listed semantic checks and recodings.

### 5.3 Poverty measure interpretation

The project's classifier applies thresholds to `sol_jan`, consumption per adult-equivalent at January 2024 prices. Its threshold boundaries are:

- Below `Extreme_line`: `EXTREME_POOR`
- At or above `Extreme_line` and below `Poverty_line`: `POOR`
- At or above `Poverty_line`: `NON_POOR`
- Missing `sol_jan`: `UNKNOWN`

The supplied file has constant values of 356,432 for `Extreme_line` and 560,127 for `Poverty_line`. The local DDI reference cautions that official value labels for the `poverty` category are not included in its variable inventory. The project mapping of code 1 to extreme poor, 2 to poor, and 3 to non-poor must therefore be confirmed against the official EICV7 codebook before being presented as authoritative. `POVERTY` is categorical; an average of the codes is not a poverty percentage.

## 6. Database design and architecture

The repository implements two connected but distinct Oracle paths:

```text
Four CSV extracts
    |
    +--> transform.py --> raw EICV7_* tables --> EICV7_ANALYSIS_V --> Notebook 04
    |
    +--> selected raw tables + lookup tables --> PKG_LOAD --> normalized *_CLEAN tables
                                                        |--> reporting views and PKG_REPORT
                                                        `--> prediction views and PKG_PREDICTION
```

The raw ingestion path creates `EICV7_POVERTY`, `EICV7_HOUSEHOLD`, `EICV7_PERSON`, `EICV7_SERVICES`, and `EICV7_LOAD_AUDIT`. Notebook 04 uses `EICV7_ANALYSIS_V`, a restricted view created by [04_create_analysis_view.sql](<../sql files/04_create_analysis_view.sql>) over `EICV7_POVERTY`. The view returns `PROVINCE`, `UR`, `AE`, `MEMBER`, `WEIGHT`, and `POVERTY` for recorded poverty codes 1, 2, and 3. It omits household and cluster identifiers, district, source-row identifiers, consumption values, and poverty thresholds.

The normalized schema in [01_tables.sql](../sql/01_tables.sql) defines location and category lookup tables; `HOUSEHOLD_CLEAN`, `HOUSEHOLD_POVERTY_CLEAN`, `PERSON_CLEAN`, and `HOUSEHOLD_SERVICE`; and application-user, application-role, audit, reject, prediction, and alert tables. The `APP_USER` and `APP_ROLE` tables are application records, not Oracle login accounts. [02_lookup_data.sql](../sql/02_lookup_data.sql) supplies province, district, area, education, water, and electricity lookup rows.

The two paths are not interchangeable. In particular, `PKG_LOAD.load_services` reads the `s5cq3` and `s5cq16` fields from `EICV7_HOUSEHOLD` to populate one normalized service row per household. The separate 225,810-row `EICV7_SERVICES` raw extract is not read by that package procedure. This distinction should be reflected in any final architecture diagram.

## 7. PL/SQL implementation

### 7.1 Loading and classification

[PKG_LOAD](../sql/03_load_package.sql) declares `load_households`, `load_poverty`, `load_services`, `load_persons`, `run_all`, and `clear_loaded_data`. Its loaders validate IDs and foreign-key lookups, household size, person age and sex codes, education levels, poverty codes, and consumption consistency. Rejections are written to `LOAD_REJECT`; summaries are printed with `DBMS_OUTPUT`. Each loader commits its work. `clear_loaded_data` deletes loaded normalized, prediction, alert, and reject data, so it is a destructive maintenance procedure and is not part of routine evidence collection.

[EICV7_CLASSIFY_POVERTY](<../sql files/01_create_poverty_classifier.sql>) validates thresholds and classifies from consumption. It is a deterministic threshold function, not a trained machine-learning model.

### 7.2 Security, audit, reports, and triggers

[04_security_rules.sql](../sql/04_security_rules.sql) defines:

- `PKG_RULES` with shared household-size and age bounds.
- `PKG_SECURITY` for role checks and the current application user.
- `PKG_HOUSEHOLD` for role-checked household additions and consumption updates.
- Triggers that recalculate poverty status after consumption updates, create an alert on transition to extreme poor, block invalid sizes and ages, and record household/poverty updates in `AUDIT_LOG`.

[05_views_reports.sql](../sql/05_views_reports.sql) defines `PKG_REPORT`, whose five procedures check access before printing report output.

### 7.3 Prediction objects and optional scheduled baseline

[06_prediction.sql](../sql/06_prediction.sql) defines feature and prediction views, `V_PREDICTION_EVAL`, and `PKG_PREDICTION`. The package can store predictions and raise a limited number of risk alerts after access checks.

[03_schedule_linear_cost.sql](<../sql files/03_schedule_linear_cost.sql>) defines a separate one-feature linear baseline using `AE` and a binary poor flag. It logs MSE and contains code that runs the procedure and creates or enables a recurring ten-minute scheduler job. It is distinct from the two methods evaluated by `V_PREDICTION_EVAL`; the scheduler script should not be run merely to collect report evidence.

## 8. Poverty analysis and results

### 8.1 Threshold-classifier consistency check

The category counts below were independently recomputed from the local household CSV using `sol_jan`, the two recorded thresholds, the `weight` column, and the project's stated 1/2/3 mapping. They match the figures in [EICV7_poverty_classifier_report.md](EICV7_poverty_classifier_report.md).

| Derived threshold category | Household records | Unweighted share of records | Household-weighted share |
|---|---:|---:|---:|
| `EXTREME_POOR` | 628 | 4.17% | 4.14% |
| `POOR` | 2,953 | 19.62% | 19.25% |
| `NON_POOR` | 11,473 | 76.21% | 76.61% |
| **Total** | **15,054** | **100.00%** | **100.00%** |

The threshold rule matched the stated recorded-code mapping for all 15,054 local records in this recomputation. This confirms internal consistency in this file only. It does not establish the official code labels, validate the deployed Oracle function, or measure predictive performance on unseen data.

### 8.2 Reporting views

[05_views_reports.sql](../sql/05_views_reports.sql) defines:

1. `V_Q1_POVERTY_BY_DISTRICT`: household counts and poverty percentage by district and province.
2. `V_Q2_SERVICES_BY_AREA`: clean-water and grid-electricity percentages by area.
3. `V_Q3_EDUCATION_HEAD_POVERTY`: poverty percentage by household-head education.
4. `V_Q4_SIZE_POVERTY`: poverty percentage by household size.
5. `V_Q5_WATER_POVERTY`: poverty percentage by drinking-water source and clean-water classification.

These views use unweighted counts and averages. The weighted classifier shares above are a separate analysis and must not be presented as outputs from these views. The SQL files define the views but do not save their result sets. No result capture for these five views was found in `screenshots/`, so their actual rates and comparisons cannot be verified or reported here.

## 9. Prediction methods and evaluation

The prediction source uses household size, area type, water cleanliness, grid electricity, and household-head education. It assigns rows to `TEST` when `MOD(ORA_HASH(household_id), 5) = 0` and to `TRAIN` otherwise. This is a deterministic household-key split, not a cluster-held-out split.

- **RULE_SCORE:** assigns one point for each of no clean water, no grid electricity, household size of at least six, and household-head education at primary level or below. A score of at least three predicts poor.
- **SEGMENT_RATE:** estimates poverty rates for training-set segments defined by household-size band, area, water, electricity, and education; it compares each segment rate with the overall training rate.
- **BASELINE_NONE_POOR:** predicts no test household as poor.

`V_PREDICTION_EVAL` calculates test-household count, accuracy, precision, and recall for the methods and baseline. These are metrics for a deterministic test partition within the available data, not evidence of performance on a new survey or future sample. No output screenshot or saved metric table was found. Therefore, this report gives **no accuracy, precision, or recall values** and does not claim that one method outperformed another. The SQL evaluation is unweighted and does not calculate cluster-aware uncertainty.

To complete this section, attach the actual `V_PREDICTION_EVAL` output, record the run date and schema, verify the target-code mapping, and discuss the fixed split and lack of cluster-aware evaluation.

## 10. Gemini AI assistant

[Notebook 04](../notebooks/04_gemini_view_assistant.ipynb) presents the interactive AI Poverty Assistant using a text question field, an Ask button, processing status, a pandas results table, and a Kinyarwanda explanation.

The notebook:

- Connects to Oracle and checks/reconnects the connection before a question is processed.
- Uses Gemini to draft a structured query plan; Python validates the plan and builds aggregate, parameterized SQL.
- Restricts queries to `EICV7_ANALYSIS_V`, permits only configured aggregate and filter operations, and builds SQL with bound filter values.
- Rejects statements other than `SELECT`, limits results to at most 50 rows, and suppresses grouped results with fewer than five rows.
- Maps known province codes to names.
- Uses Gemini Interactions with `store=False`; temporary HTTP 429/500/502/503/504 responses are retried up to three attempts with increasing waits. HTTP 401 and 404 are not retried.
- Keeps the Oracle table visible if temporary Gemini retries are exhausted. Aggregate results are sent to Gemini by default; `GEMINI_SEND_AGGREGATES=false` keeps them local and disables the explanation request.

The approved view excludes household, person, cluster, and source-row identifiers, as well as consumption amounts and thresholds. This and the small-group suppression reduce disclosure risk but are not a guarantee of anonymity.

The notebook configuration requires `ORACLE_USER=ai_reader` from `.env`, checks that the connected Oracle user is `AI_READER`, and queries the owner-qualified view `EICV7.EICV7_ANALYSIS_V`. The project owner reports that `AI_READER` was created in `XEPDB1` through the `SYSTEM` connection and granted `CREATE SESSION` and `SELECT` on this view. The owner also reports successfully connecting as `AI_READER`, receiving a count of 15,054 from `SELECT COUNT(*) FROM EICV7.EICV7_ANALYSIS_V`, and testing the Gemini assistant successfully. Saved Notebook 04 output independently shows the connected user as `AI_READER` in `XEPDB1` and discovers the approved view. These are the reported grants; no broad role grant was reported, and no separate grant-audit output is saved in the project. Passwords and API keys remain in `.env` and are not included here.

The workspace also contains [04_gemini_view_assistant.py](../notebooks/04_gemini_view_assistant.py), which lacks the notebook's current widget, reconnection, and retry flow. The `.ipynb` is the documented assistant implementation.

## 11. Charts and visualizations

[Notebook 05](../notebooks/05_charts_findings.ipynb) contains charts for district poverty rates, clean-water and electricity access, and poverty by household-head education. The chart cells use hard-coded Python lists; they do not calculate the values from the supplied CSVs or execute the reporting views. The notebook contains no source calculations, denominators, or query output, so the values below cannot be independently verified from project evidence.

The findings below reproduce the supplied chart values and are presented as reported, unweighted sample results—not as verified outputs from the SQL views or as nationally representative estimates.

### Three Main Findings

**Finding 1: Poverty levels differ across districts**

The displayed chart lists Nyamagabe at 43.6% and Gisagara at 39.9% as its two highest district values. This suggests differences among the displayed rates, but the hard-coded values do not allow the district rates or ranking to be independently checked.

**Finding 2: Rural households have less access to basic services**

The chart values show higher access in urban areas than rural areas for both services. Clean-water access is listed as 97.2% in urban areas and 86.2% in rural areas. Electricity access is listed as 83.4% in urban areas and 35.7% in rural areas. The displayed electricity gap is larger, but the underlying calculations are not included.

**Finding 3: Education level is related to household poverty**

The chart lists a poverty rate of 34.8% for households whose heads had no schooling and 26.9% for those whose heads had primary education. It lists 5.3% for upper secondary and 0% for tertiary education. These displayed values suggest an association, but they do not show that education alone causes poverty. The chart's education categories should be checked against the lookup data before publication.

**Limitation**

These findings are based on the available sample results and are unweighted. Therefore, they should not be presented as nationally representative poverty estimates. The results describe relationships in the analysed data and do not prove cause and effect.

## 12. Testing and validation evidence

### 12.1 Evidence available

- **CSV inspection:** `transform.py --inspect` completed locally without Oracle access and reported the four row/column counts in Section 5.
- **Classifier recomputation:** A separate read-only calculation from the local poverty CSV reproduced the category counts and weighted shares in Section 8, with zero disagreements under the project's code mapping.
- **AI_READER connection:** Saved output in Notebook 04 identifies `AI_READER` in `XEPDB1` and shows approved-view discovery. The project owner reports a successful count of 15,054 from the approved view and a successful Gemini assistant test.
- **Oracle loader screenshot:** [Screenshot 2026-12-08 201309.png](<../screenshots/Screenshot 2026-12-08 201309.png>) displays `PKG_LOAD.clear_loaded_data` followed by `PKG_LOAD.run_all`. It shows 15,054 rows read/loaded with zero rejects for household, poverty, and services; for persons it shows 62,110 read, 62,109 loaded, and one `BAD_AGE` rejection. It ends with “PL/SQL procedure successfully completed.”

The screenshot is evidence of that historical run only. It also shows that `clear_loaded_data` was called before loading, so it documents a destructive clear-and-reload sequence, not a safe read-only query. It does not prove the current database state.

![SQL Developer package load output](<../screenshots/Screenshot 2026-12-08 201309.png>)

### 12.2 Evidence not available in the project folder

[Screenshot 2026-12-08 151934.png](<../screenshots/Screenshot 2026-12-08 151934.png>) shows a household load and count output but has a truncated error indicator at the bottom, so it is not treated as complete success evidence.

The screenshots directory contains two images. [Screenshot 2026-12-08 151934.png](<../screenshots/Screenshot 2026-12-08 151934.png>) shows a household load and count, but has a truncated error indicator. [Screenshot 2026-12-08 201309.png](<../screenshots/Screenshot 2026-12-08 201309.png>) documents the historical normalized load described above. Neither image shows results for the five analysis views, `V_PREDICTION_EVAL`, or database object/error checks. The Notebook 04 output shows the `AI_READER` connection and view discovery, but the count result and Gemini response are not saved as screenshots or notebook result outputs; those two successes are reported by the project owner.

No dedicated automated test suite is tracked in the project. This report correction did not execute database commands or Gemini requests.

## 13. Limitations and challenges

1. **Code labels:** The project's poverty mapping is internally consistent with the supplied poverty file but needs confirmation against the official NISR value labels and methodology.
2. **Survey design:** The five report views are unweighted. Population-representative inference requires the correct weights and survey design; the assistant view does not expose cluster or strata variables for design-based uncertainty.
3. **Separate data paths:** Raw ingestion, normalized package loading, and the assistant view are distinct. The normalized service loader uses household-file columns rather than the separate raw service-access table.
4. **Prediction evidence:** Metrics are defined in SQL but no result values were available. The split is not cluster-held-out, and no weighted metrics or uncertainty estimates are defined.
5. **Chart provenance and categories:** Notebook 05 hard-codes chart values without source calculations. Its chart lists “Nursery” but omits “ECD”, while the lookup data defines ECD and Nursery as separate categories. Confirm the category mapping and source calculations before treating the education rates as verified.
6. **External service dependency:** Gemini explanations depend on API availability, model access, and credentials; the retry fallback preserves query results but not an explanation.
7. **Repository consistency:** The standalone Python copy of Notebook 04 does not match the current notebook behavior. An additional root-level `PKG_LOAD_recovered.sql` contains a repeated package body; use `sql/03_load_package.sql` as the package source unless the extra copy is reconciled.
8. **Database state:** Source files and historical screenshots do not establish the current deployment status or current table counts.

## 14. Conclusion and recommendations

The repository contains code for structural CSV ingestion, normalized Oracle loading, threshold-based poverty classification, descriptive reporting, proxy prediction, and aggregate Gemini-assisted querying. Local inspection confirms the CSV row counts, and a reproducible check confirms the threshold-classifier consistency summary. A historical SQL Developer screenshot records a `PKG_LOAD.run_all` session, including one rejected person record for `BAD_AGE`.

Section 11 records three unweighted chart findings, but their values and category mapping cannot be independently verified without source calculations or query results. They are not nationally representative estimates and do not establish cause and effect. The five reporting-view results and comparative prediction metrics remain unavailable. `AI_READER` provisioning and testing are reported complete, and the saved notebook output confirms its connection. The system should be described as exploratory, not as a causal model or household-eligibility tool.

### Recommendations before submission

1. Add the actual screenshots or exported results for all five reporting views, `V_PREDICTION_EVAL`, object status/errors, and normalized-table counts.
2. Capture current object-status results from the EICV7 schema; distinguish current compilation status from the historical loader screenshot.
3. Verify and cite the official poverty-category code labels and poverty methodology.
4. Trace the Notebook 05 values to data and calculations, confirm the education-category mapping, and record the weighting method.
5. Explain the raw-versus-normalized data paths and the separate services extract in the architecture diagram.
6. Record the Oracle, Python, package, and Gemini model versions used for the final evidence capture.
7. Preserve sanitized screenshots and SQL outputs without credentials, household identifiers, or person identifiers.
8. Review staged and untracked repository changes before committing the submission, and do not run `clear_loaded_data` or the recurring scheduler script merely to refresh evidence.
9. Keep a sanitized grant-audit result and evidence of the approved-view count and Gemini notebook test if these are required for submission; exclude passwords and API keys.

## References to project implementation

- [Main README](../README.md)
- [Dataset documentation](../README_EICV7_Poverty_Analysis.md)
- [CSV loader](../transform.py)
- [Cleaning decisions](cleaning_decisions.md)
- [Threshold classifier report](EICV7_poverty_classifier_report.md)
- [Normalized table definitions](../sql/01_tables.sql)
- [Lookup data](../sql/02_lookup_data.sql)
- [PKG_LOAD source](../sql/03_load_package.sql)
- [Security rules and triggers](../sql/04_security_rules.sql)
- [Reporting views and package](../sql/05_views_reports.sql)
- [Prediction views and package](../sql/06_prediction.sql)
- [Gemini analysis view](<../sql files/04_create_analysis_view.sql>)
- [Notebook 04](../notebooks/04_gemini_view_assistant.ipynb)
- [Notebook 05](../notebooks/05_charts_findings.ipynb)
