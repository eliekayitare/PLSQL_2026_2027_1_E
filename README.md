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
|   `-- (downloaded locally; source files are not included in the repository)
|-- notebooks/
|   |-- 04_gemini_view_assistant.ipynb
|   |-- 04_gemini_view_assistant.py
|   `-- 05_charts_findings.ipynb
|-- report/
|   |-- EICV7_Final_Project_Report.md
|   |-- EICV7_poverty_classifier_report.md
|   |-- cleaning_decisions.md
|-- screenshots/
|-- sql/
|   |-- 01_tables.sql
|   |-- 02_lookup_data.sql
|   |-- 03_load_package.sql
|   |-- 04_security_rules.sql
|   |-- 05_views_reports.sql
|   `-- 06_prediction.sql
|-- sql files/
|   |-- 01_create_poverty_classifier.sql
|   |-- 02_poverty_analysis.sql
|   |-- 03_schedule_linear_cost.sql
|   `-- 04_create_analysis_view.sql
|-- init.sql
|-- program1.sql
|-- PKG_LOAD_recovered.sql
|-- transform.py
|-- requirements.txt
|-- README.md
`-- README_EICV7_Poverty_Analysis.md
```

`README_EICV7_Poverty_Analysis.md` is the dataset reference: it describes the EICV7 source, variables, and interpretation cautions. This README describes the software and analysis files.

## Dataset and loading

The data come from the National Institute of Statistics of Rwanda (NISR) Integrated Household Living Conditions Survey (EICV7), 2023-2024. The microdata are available through the [NISR Rwanda National Data Archive EICV7 catalog](https://microdata.statistics.gov.rw/index.php/catalog/119). Anyone repeating this work must download the required files from NISR; the CSV microdata are not included in this repository. The `csv/` directory is ignored by Git and is for local downloads.

**Terms of use:** The NISR terms do not allow redistribution of the microdata; each user must obtain and use the files in accordance with the terms on the NISR archive.

The following CSV extracts are required by the loader. Their observation units and destinations are:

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

## SQL scripts and execution order

The project does not include SQL to create the `EICV7` Oracle schema itself. Run the data and normalized-schema scripts as `EICV7` in `XEPDB1`; `transform.py` writes into whichever schema is set in `ORACLE_USER`. The scripts use unqualified table names, so the connection schema must be the one that owns the matching raw and normalized tables. Use an authorized DBA/SYSTEM connection only for the separate `AI_READER` account steps below.

### Workflow A: raw CSV, poverty classifier, and Gemini view

This workflow does not require the normalized tables in `sql/01_tables.sql`.

1. From the project root, inspect the CSVs without an Oracle connection:

   ```powershell
   python transform.py --inspect
   ```

2. Load the four CSVs as `EICV7`. Set the environment variables for the target `XEPDB1` service before running `python transform.py`. The loader creates the raw `EICV7_*` tables and `EICV7_LOAD_AUDIT`.
3. As `EICV7` in `XEPDB1`, run `sql files/01_create_poverty_classifier.sql`. This creates or replaces `EICV7_CLASSIFY_POVERTY`. It is needed by the analysis examples and normalized loader.
4. Run `sql files/02_poverty_analysis.sql` as `EICV7`. It contains read-only `SELECT` examples; it requires `EICV7_POVERTY` and the classifier function.
5. After raw loading, run `sql files/04_create_analysis_view.sql` as `EICV7`. It creates or replaces `EICV7_ANALYSIS_V` over `EICV7_POVERTY`; this is the only approved view used by Notebook 04.
6. To provision the assistant account in a new environment, connect as SYSTEM/DBA to `XEPDB1` and check whether `AI_READER` exists before creating it:

   ```sql
   SELECT USERNAME FROM DBA_USERS WHERE USERNAME = 'AI_READER';
   ```

   Create the account only if absent, entering its password locally in SQL Developer. Do not save an actual password in this README, a SQL file, or source control. Grant only the session privilege:

   ```sql
   GRANT CREATE SESSION TO AI_READER;
   ```

   Then connect as the view owner, `EICV7`, and grant access to that view only:

   ```sql
   GRANT SELECT ON EICV7.EICV7_ANALYSIS_V TO AI_READER;
   ```

   Do not grant `CONNECT`, `RESOURCE`, `DBA`, or unnecessary system/object privileges. `CREATE SESSION` is required for login; the view grant is the assistant's data access.
7. In the project-root `.env`, set `ORACLE_USER=ai_reader`, the Oracle DSN/password locally, and `GEMINI_API_KEY` locally. Notebook 04 reads `.env`, checks that the connected user is `AI_READER`, and queries the owner-qualified `EICV7.EICV7_ANALYSIS_V`. Never put actual passwords or API keys in the notebook or README. The repository `.gitignore` excludes `.env`.

### Workflow B: normalized tables, PL/SQL, reports, and prediction

The normalized workflow depends on the raw source tables. For a **new combined EICV7 schema**, follow this order so that `sql/01_tables.sql` runs before any raw tables are created. Raw-only use does not require these normalized tables. For an existing project schema, inspect the objects created by this script before proceeding: it has no existence guards, and the project provides no upgrade or migration script. Do not execute it blindly just because normalized objects are missing.

1. As `EICV7`, run `sql/01_tables.sql` once in the new schema. It creates the normalized tables, application role/user tables, audit/reject, prediction, and alert tables. It has no existence guards and is not an upgrade script.
2. Run `sql/02_lookup_data.sql` after the tables are created. It inserts and commits the lookup rows; run it once only.
3. Complete Workflow A steps 1–3. The raw CSVs are loaded by the project's root-level Python script, `transform.py` (run as `EICV7` with `ORACLE_DSN`, `ORACLE_USER`, and `ORACLE_PASSWORD` set; see Installation step 2). This is not a SQL load script. Workflow A step 4 is an optional read-only analysis. Step 5 creates the separate Gemini view and can be run after the raw load.
4. Compile `sql/03_load_package.sql` after the normalized tables/lookups, raw tables, and classifier function exist. This defines `PKG_LOAD`; it does not call the loaders automatically.
5. Run `sql/04_security_rules.sql` after the tables and classifier exist. It merges the sample application roles/users and creates `PKG_RULES`, `PKG_SECURITY`, `PKG_HOUSEHOLD`, and validation/audit/alert triggers.
6. Only when the normalized data should be loaded, call `PKG_LOAD.RUN_ALL` as `EICV7`. It reads `EICV7_POVERTY`, `EICV7_HOUSEHOLD`, and `EICV7_PERSON`, uses the lookup tables, writes normalized rows/rejects, and commits each loader. `PKG_LOAD.LOAD_SERVICES` reads water and lighting fields from `EICV7_HOUSEHOLD`; it does not load the separate `EICV7_SERVICES` extract.
7. After normalized data is loaded, compile `sql/05_views_reports.sql`. It creates the five `V_Q*` analysis views and `PKG_REPORT`; it defines reports but does not save or print view results by itself. The package procedures check `PKG_SECURITY` access and print with `DBMS_OUTPUT`.
8. If prediction objects are required, compile `sql/06_prediction.sql` after `PKG_SECURITY`, the normalized tables/data, and raw `EICV7_PERSON` are available. It creates prediction feature/evaluation views and `PKG_PREDICTION`; it does not run the prediction procedures automatically. `SELECT * FROM V_PREDICTION_EVAL` reads the evaluation view. `PKG_PREDICTION.RUN_PREDICTIONS` deletes and rebuilds saved predictions, while `RAISE_RISK_ALERTS` inserts alerts; call them only when those data changes are intended.

### Optional, destructive, and diagnostic SQL

- **Do not rerun casually:** `sql/01_tables.sql` attempts to create its tables again; `sql/02_lookup_data.sql` inserts duplicate lookup rows if repeated.
- **Raw reload:** `transform.py --replace` drops existing staging/destination tables before rebuilding them. Use it only when replacement is intended.
- **Normalized reload:** `PKG_LOAD.CLEAR_LOADED_DATA` deletes normalized household, poverty, person, service, prediction, alert, and reject rows (but not the raw tables or lookups). It commits. Do not call it as routine setup. `PKG_LOAD.RUN_ALL` also commits as it loads; do not repeat it over already-loaded data without planning for duplicate keys.
- **Prediction writes:** `PKG_PREDICTION.RUN_PREDICTIONS` replaces saved predictions; `RAISE_RISK_ALERTS` adds records. These are separate from the read-only `V_PREDICTION_EVAL` query.
- **Other root SQL files:** `init.sql` only lists the current schema's tables. `program1.sql` lists tables and previews rows from `EICV7_HOUSEHOLD`. `PKG_LOAD_recovered.sql` contains a repeated `PKG_LOAD` package body; use `sql/03_load_package.sql` as the canonical source and do not run the recovered copy as part of setup.

Use SQL Developer's **Run Script** action for scripts containing PL/SQL blocks, `/` terminators, or `SHOW ERRORS`. The project files define objects and sample operations; they do not prove that every object is currently compiled or that every query result has been captured.

### Optional scheduler and linear-cost workflow

`sql files/03_schedule_linear_cost.sql` is separate from the prediction workflow. As `EICV7` in `XEPDB1`, it creates the cost log table if missing, creates or replaces `EICV7_COMPUTE_LINEAR_COST`, runs the procedure immediately (appending a log row), then creates `EICV7_LR_COST_10MIN` or changes its interval and enables it. It requires `CREATE PROCEDURE`, `CREATE TABLE`, and `CREATE JOB`. `EICV7_LR_COST_10MIN` is currently disabled. **Do not run this script**: rerunning it can enable the recurring job.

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

`sql/06_prediction.sql` defines household features, a deterministic training/test split using `ORA_HASH`, two prediction methods, an all-non-poor baseline, and `V_PREDICTION_EVAL`:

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

`transform.py` reads Oracle connection details from process environment variables; it does not load the `.env` file. Run inspection first; it does not require Oracle:

```powershell
.\.venv\Scripts\python.exe transform.py --inspect
```

Review the inspection output. To load the files as `EICV7` in `XEPDB1`, set the connection variables locally in PowerShell, then run the loader:

```powershell
$env:ORACLE_DSN = "host:1521/XEPDB1"
$env:ORACLE_USER = "EICV7"
$env:ORACLE_PASSWORD = "your_oracle_password"
.\.venv\Scripts\python.exe transform.py
```

The password above is a placeholder; enter the real value only in your local shell. Do not use `--replace` unless replacing existing raw tables is intended. Keep credentials out of scripts and source control.

### 3. Configure and run notebook 04

The notebook loads the following values from a project-root `.env` file (or the process environment):

```text
ORACLE_DSN=host:1521/XEPDB1
ORACLE_USER=ai_reader
ORACLE_PASSWORD=your_oracle_password
GEMINI_API_KEY=your_gemini_api_key
```

These are placeholder values, not real credentials. Set the Oracle password and Gemini API key only in your ignored project-root `.env` file; never paste actual values into this README or notebook. The repository's `.gitignore` excludes `.env`. Before running Notebook 04, complete Workflow A above: create `EICV7_ANALYSIS_V` as `EICV7`, and provision `AI_READER` with only `CREATE SESSION` and `SELECT` on that view. Optionally set `GEMINI_MODEL` and `GEMINI_SEND_AGGREGATES`.

In VS Code, open the notebook, select the project `.venv` Python interpreter as the kernel, and run cells from top to bottom. Enter a question in the text area and click **Ask**. Run the final connection-closing cell only after finishing with the assistant.

### 4. Set up the normalized schema

Follow **Workflow B: normalized tables, PL/SQL, reports, and prediction** in the SQL execution order section. It depends on the raw source tables, and `sql/01_tables.sql` is for a new schema only. When both workflows share a fresh schema, create the normalized tables and lookups before loading raw CSVs. Do not rerun table creation or lookup inserts in an existing schema.

## Limitations and responsible interpretation

- The included extracts and code do not by themselves establish that all database objects compile, are deployed, or have been tested in the current Oracle instance.
- Check EICV7 code labels and methodology in the official documentation. In particular, keep the categorical `POVERTY` field distinct from a poverty-rate measure; use an appropriate binary/status derivation for percentages.
- The five report views are unweighted; use survey weights and the survey design where population-representative estimates are required.
- Prediction methods are rule/segment approaches, not causal models. The deterministic hash split is not a cluster-held-out evaluation. Review model assumptions, the poverty-code mapping, and evaluation metrics before drawing conclusions.
- Notebook 05's hard-coded chart values have no data provenance established by the notebook itself.
- Aggregate suppression and identifier exclusion reduce disclosure risk but are not a guarantee of anonymity. Avoid adding direct identifiers or sharing sensitive data with Gemini.
- The scheduled `AE` baseline is distinct from the two prediction methods and should be used only when recurring database jobs are intentional.

This project supports exploratory analysis and learning. It is not, on its own, a basis for household eligibility or policy decisions.
