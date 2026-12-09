# EICV7 Rwanda Household Poverty Analysis

This project combines Python-based CSV ingestion, Oracle SQL/PLSQL data structures and analysis, Jupyter notebooks, and a Gemini-powered aggregate-query assistant. It is intended for learning and exploratory analysis of Rwanda's EICV7 household survey data.

The repository contains two related but distinct Oracle data paths:

1. `transform.py` loads the supplied CSV extracts into raw `EICV7_*` tables.
2. `PKG_LOAD` reads selected raw tables and loads the normalized `*_clean` tables used by the application, reporting, and prediction scripts.

Notebook 04 uses a separate restricted view over `EICV7_POVERTY`. The files define these workflows; this README does not claim that every script has been deployed or rerun against a live database.

## Objectives

- Load and structurally validate the supplied EICV7 CSV extracts in Oracle.
- Organize household, poverty, person, service, lookup, security, audit, and prediction data.
- Provide SQL examples and report views for poverty and household living conditions.
- Compare implemented rule-score and segment-rate prediction approaches.
- Explore the data with notebooks and ask aggregate questions in English or Kinyarwanda using Gemini.

## Technologies

- Oracle Database, SQL, and PL/SQL; Oracle SQL Developer for database work.
- Python, pandas, matplotlib, scikit-learn, and `python-oracledb`.
- Jupyter Notebook and VS Code; `ipykernel` and `ipywidgets`.
- Gemini API through Google's `google-genai` SDK.
- Git and GitHub for version control.

Python dependencies are listed in `requirements.txt`. It requires NumPy 2.2 or newer, so use Python 3.10 or newer with compatible package versions.

## Project structure

```text
.
|-- csv/
|   |-- CS_EICV7_poverty_file.csv
|   |-- CS_S01_S5_S7_Household.csv
|   |-- CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.csv
|   `-- CS_S5F_access_to_services.csv
|-- notebooks/
|   |-- 04_gemini_view_assistant.ipynb
|   |-- 04_gemini_view_assistant.py
|   `-- 05_charts_findings.ipynb
|-- report/
|   |-- cleaning_decisions.md
|   `-- EICV7_poverty_classifier_report.md
|-- screenshots/
|-- sql/
|   |-- 01_tables.sql
|   |-- 02_lookup_data.sql
|   |-- 03_load_package.sql
|   |-- 04_security_rules.sql
|   |-- 05_views_reports.sql
|   `-- sql/sql/06_prediction.sql
|-- sql files/
|   |-- 01_create_poverty_classifier.sql
|   |-- 02_poverty_analysis.sql
|   |-- 03_schedule_linear_cost.sql
|   `-- 04_create_analysis_view.sql
|-- transform.py
|-- requirements.txt
|-- README.md
`-- README_EICV7_Poverty_Analysis.md
```

`README_EICV7_Poverty_Analysis.md` is the dataset reference: it describes the EICV7 source, variables, and interpretation cautions. This README describes the software and analysis files.

## Dataset and loading

The included CSVs are extracts from Rwanda's EICV7 survey (October 2023 - October 2024), documented by the National Institute of Statistics of Rwanda. Their observation units and loader destinations are:

| CSV extract | Observation unit | Raw Oracle table |
|---|---|---|
| `CS_EICV7_poverty_file.csv` | Household | `EICV7_POVERTY` |
| `CS_S01_S5_S7_Household.csv` | Household | `EICV7_HOUSEHOLD` |
| `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.csv` | Person within household | `EICV7_PERSON` |
| `CS_S5F_access_to_services.csv` | Household service record | `EICV7_SERVICES` |

`transform.py` checks CSV headers, row widths, Oracle identifier rules, field lengths, and whether columns can be represented as numbers. It creates staging tables, inserts rows in batches, promotes completed staging tables, and writes load metadata to `EICV7_LOAD_AUDIT`. It adds a `SOURCE_ROW` column and maps blank values to `NULL`. It does not recode survey answers, join extracts, or implement the detailed cleaning decisions in `report/cleaning_decisions.md`.

The loader's default behavior is not to replace an existing destination table. Use `--replace` only when intentionally replacing tables: the option drops existing staging/destination tables as part of rebuilding them. `--inspect` validates and profiles the CSVs without connecting to Oracle.

### Poverty-code interpretation

The source documentation does not supply authoritative value labels for every poverty field. The normalized loader, analysis examples, and assistant code use the project mapping `POVERTY` 1 = extreme poor, 2 = poor, and 3 = non-poor; confirm this mapping against the official EICV7 codebook before reporting it as authoritative. `POVERTY` is categorical, not a percentage. Do not interpret an average of its codes as a poverty rate. The threshold function derives a separate status from consumption per adult-equivalent and poverty thresholds.

## Oracle design and PL/SQL

The normalized application schema is defined in `sql/01_tables.sql`. It includes location and category lookups; household, poverty, person, and service tables; application roles and users; audit and load-reject tables; and prediction and alert tables. The script is for a **new, empty schema** and is not an upgrade script. `sql/02_lookup_data.sql` populates lookup values and is intended to be run once.

`sql/03_load_package.sql` defines package `PKG_LOAD`:

- `load_households`, `load_poverty`, `load_services`, and `load_persons` validate and load their respective normalized data.
- `run_all` calls those loaders in parent-before-child order.
- Rejected rows are recorded in `LOAD_REJECT`, with reason counts printed through `DBMS_OUTPUT`.
- Each loader commits its work. `clear_loaded_data` deletes loaded application and prediction data; do not call it unless clearing those records is intentional.

Other implemented PL/SQL objects include:

- `EICV7_CLASSIFY_POVERTY` in `sql files/01_create_poverty_classifier.sql`, which classifies consumption using supplied or default poverty thresholds and validates its inputs.
- `PKG_RULES`, `PKG_SECURITY`, and `PKG_HOUSEHOLD` in `sql/04_security_rules.sql`. They define shared size/age limits, role-based access checks, and guarded household insert/consumption-update procedures.
- Triggers in `sql/04_security_rules.sql` that recalculate poverty status after consumption updates, create alerts when status changes to extreme poor, reject invalid household sizes or ages, and record household/poverty updates in `AUDIT_LOG`.
- `PKG_REPORT` in `sql/05_views_reports.sql`, whose five report procedures check access before displaying their corresponding reports.

These are source definitions. Consult Oracle compilation output and the target schema before treating them as deployed or valid in a particular database.

## Poverty analysis and report views

`sql/05_views_reports.sql` defines five views:

| View | Summary |
|---|---|
| `V_Q1_POVERTY_BY_DISTRICT` | Household counts and poor-household percentage by district and province. |
| `V_Q2_SERVICES_BY_AREA` | Clean-water and grid-electricity percentages by urban/rural area. |
| `V_Q3_EDUCATION_HEAD_POVERTY` | Poor-household percentage by household-head education level. |
| `V_Q4_SIZE_POVERTY` | Poor-household percentage by household size. |
| `V_Q5_WATER_POVERTY` | Poor-household percentage by drinking-water source and cleanliness. |

The view calculations use counts and averages over the available rows; they are not survey-weighted estimates. `sql files/02_poverty_analysis.sql` contains examples for calling the classifier, comparing derived categories with recorded codes, and calculating household-weighted shares by province. It is query code, not a saved set of verified results.

The Gemini notebook uses `EICV7_ANALYSIS_V`, created by `sql files/04_create_analysis_view.sql` from `EICV7_POVERTY`. The view exposes province and area codes, household-size measures, survey weight, and the recorded poverty category; it excludes direct household/cluster identifiers, source-row identifiers, consumption amounts, and poverty thresholds.

## Prediction methods and evaluation

`sql/sql/sql/06_prediction.sql` defines household features, a deterministic training/test split using `ORA_HASH`, two prediction methods, an all-non-poor baseline, and `V_PREDICTION_EVAL`:

- **RULE_SCORE:** adds one point for each of no clean water, no grid electricity, household size of at least six, and household-head education at primary level or below; a score of at least three predicts poor.
- **SEGMENT_RATE:** calculates poverty rates for combinations of household-size band, area, water, electricity, and education using the training portion, then compares a segment rate with the overall training rate.
- **BASELINE_NONE_POOR:** predicts that no test household is poor, for comparison.

`V_PREDICTION_EVAL` calculates accuracy, precision, and recall on the same test households. The SQL defines how to calculate these metrics; this README does not report metric values or claim the evaluation was rerun. `PKG_PREDICTION.RUN_PREDICTIONS` stores predictions after an access check, and `RAISE_RISK_ALERTS` can add a limited number of alerts.

There is also a separate one-feature `AE` linear-regression baseline in `sql files/03_schedule_linear_cost.sql`. **Do not run this as part of routine setup:** it calls the cost procedure and creates or enables a recurring ten-minute Oracle Scheduler job.

## Jupyter notebooks

- `notebooks/04_gemini_view_assistant.ipynb` provides the interactive AI Poverty Assistant. It is the notebook for querying the approved Oracle view.
- `notebooks/04_gemini_view_assistant.py` is also present, but does not contain the notebook's current widget, reconnection, and Gemini-retry flow. Use the `.ipynb` for the documented interactive assistant.
- `notebooks/05_charts_findings.ipynb` contains charts for district poverty, water/electricity access, and education. Its chart values are hard-coded in the notebook rather than loaded from the CSVs or Oracle. Verify and document their source before treating them as project findings.

The earlier notebooks 01-03 are not present in the current project tree.

## Gemini AI assistant

Notebook 04 connects to Oracle and Gemini. Gemini drafts a structured query plan from the question; Python validates the plan and `build_aggregate_query()` constructs the SQL. The query builder uses only `EICV7_ANALYSIS_V`, restricts operations to approved aggregates and filters, binds filter values, and the callback rejects non-`SELECT` or prohibited statements before execution.

The notebook displays aggregate results in a pandas table and asks Gemini for an explanation in Kinyarwanda. It translates known province codes to names and suppresses result groups with fewer than five rows. It reconnects when the saved Oracle connection is stale. Gemini requests use stateless Interactions (`store=False`) and retry temporary HTTP 429/500/502/503/504 responses up to three attempts with increasing waits; invalid-key (401) and unavailable-model (404) errors are not retried. If retries are exhausted, the Oracle results remain visible and the notebook reports that the explanation is unavailable.

By default, the question, approved-view schema, and aggregate results are sent to Gemini for the explanation. Set `GEMINI_SEND_AGGREGATES=false` to keep aggregate results local; in that mode the notebook does not request the Gemini explanation. The notebook does not send household-level query results because it only queries the approved aggregate view.

## Installation, configuration, and execution

### 1. Create the Python environment

From the project root in PowerShell:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

### 2. Inspect and load the CSVs

`transform.py` reads Oracle connection details from process environment variables; it does not load the `.env` file. Set them in the PowerShell session before running the loader:

```powershell
$env:ORACLE_DSN = "host:1521/service"
$env:ORACLE_USER = "your_schema"
$env:ORACLE_PASSWORD = "your_password"
.\.venv\Scripts\python.exe transform.py --inspect
```

Review the inspection output. To load the files into a schema where the destination tables do not already exist:

```powershell
.\.venv\Scripts\python.exe transform.py
```

Do not use `--replace` unless replacing existing raw tables is intended. Keep credentials out of scripts and source control.

### 3. Configure and run notebook 04

The notebook loads the following values from a project-root `.env` file (or the process environment):

```text
ORACLE_DSN=host:1521/service
ORACLE_USER=your_schema
ORACLE_PASSWORD=your_password
GEMINI_API_KEY=your_gemini_api_key
```

Optionally set `GEMINI_MODEL` and `GEMINI_SEND_AGGREGATES`. The repository's `.gitignore` excludes `.env`; do not commit credentials. Before using notebook 04, create or confirm `EICV7_ANALYSIS_V` by running `sql files/04_create_analysis_view.sql` as a schema with access to `EICV7_POVERTY`.

In VS Code, open the notebook, select the project `.venv` Python interpreter as the kernel, and run cells from top to bottom. Enter a question in the text area and click **Ask**. Run the final connection-closing cell only after finishing with the assistant.

### 4. Set up the normalized schema (only for a new schema)

The normalized path is separate from the notebook view. For a new, empty Oracle schema, the source dependencies are:

1. Load the raw CSV tables as described above.
2. Run `sql files/01_create_poverty_classifier.sql`.
3. Run `sql/01_tables.sql`, then run `sql/02_lookup_data.sql` once.
4. Compile `sql/03_load_package.sql`.
5. If normalized tables need loading, call `PKG_LOAD.RUN_ALL` only after confirming the raw source tables, lookup mappings, and destination schema are ready. The package commits rows; do not rerun it against already-loaded data without planning for duplicates.
6. Run `sql/04_security_rules.sql`, then `sql/05_views_reports.sql`.
7. Run `sql/sql/sql/06_prediction.sql` if prediction objects are required.

Use SQL Developer's **Run Script** action for scripts containing PL/SQL blocks, `/` terminators, or `SHOW ERRORS`. Do not run `sql/01_tables.sql` on an existing schema: it creates tables and is explicitly intended for a new empty schema. `sql/02_lookup_data.sql` is intended to run once.

## Limitations and responsible interpretation

- The included extracts and code do not by themselves establish that all database objects compile, are deployed, or have been tested in the current Oracle instance.
- Check EICV7 code labels and methodology in the official documentation. In particular, keep the categorical `POVERTY` field distinct from a poverty-rate measure; use an appropriate binary/status derivation for percentages.
- The five report views are unweighted; use survey weights and the survey design where population-representative estimates are required.
- Prediction methods are rule/segment approaches, not causal models. The deterministic hash split is not a cluster-held-out evaluation. Review model assumptions, the poverty-code mapping, and evaluation metrics before drawing conclusions.
- Notebook 05's hard-coded chart values have no data provenance established by the notebook itself.
- Aggregate suppression and identifier exclusion reduce disclosure risk but are not a guarantee of anonymity. Avoid adding direct identifiers or sharing sensitive data with Gemini.
- The scheduled `AE` baseline is distinct from the two prediction methods and should be used only when recurring database jobs are intentional.

This project supports exploratory analysis and learning. It is not, on its own, a basis for household eligibility or policy decisions.
