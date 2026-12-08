# EICV7 CSV to Oracle loader

This Python ETL reads CSV files from `csv/`, validates and profiles the columns, and loads their records into Oracle tables. It stores the data as separate relational tables for analysis rather than generating a large PL/SQL script containing data literals.

## Tables and organization

| CSV | Oracle table | Grain |
| --- | --- | --- |
| `CS_EICV7_poverty_file.csv` | `EICV7_POVERTY` | Household |
| `CS_S01_S5_S7_Household.csv` | `EICV7_HOUSEHOLD` | Household |
| `CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.csv` | `EICV7_PERSON` | Person within household |
| `CS_S5F_access_to_services.csv` | `EICV7_SERVICES` | Service record within household |

Survey columns are preserved with uppercase names. Each table includes `SOURCE_ROW`, the original data-row position. Columns containing only valid numeric values (and/or blanks) become Oracle `NUMBER`; mixed or non-numeric columns become `VARCHAR2(4000 CHAR)`. Empty values become `NULL`. The loader does not impose unverified primary/foreign-key assumptions. It indexes `HHID` when present and records the source name, row count, and load timestamp in `EICV7_LOAD_AUDIT`.

## Transformation process

1. List and sort CSV files in the input directory.
2. Read each header and validate that column names are unique, valid Oracle identifiers.
3. Scan each file to count rows, validate field counts, infer numeric/text columns, and reject values longer than Oracle's 4,000-character `VARCHAR2` limit.
4. Create an Oracle staging table using the inferred column types.
5. Re-read the CSV using Python's standard CSV parser, convert numeric values to `Decimal`, map blank values to `NULL`, and insert rows in batches.
6. Once the file is loaded and checked, promote the staging table to its destination name, create the household index, and update the load audit.

The loader uses UTF-8 and supports quoted fields, escaped quotes, and embedded newlines. It does not change survey answers, calculate new measures, or join extracts; each source remains a transparent, separately queryable dataset. If loading fails, the target table is not replaced; an incomplete staging table may remain and can be rebuilt with `--replace`.

## Notebook workflow

The notebooks are organized in the order of the analysis:

1. `notebooks/01_schema_exploration.ipynb` loads the CSVs, profiles schemas and missing values, checks household grain, and compares observed poverty codes with the threshold rule.
2. `notebooks/02_cleaning_preprocessing.ipynb` compares dropping incomplete rows, mean/mode, median/mode, and explicit missing-value sentinels. It shows a train-only preprocessing pipeline.
3. `notebooks/03_linear_regression_cost.ipynb` fits a cluster-held-out linear-probability baseline, reports its coefficients and MSE cost, evaluates predictions, and demonstrates a new-household input.
4. `notebooks/04_gemini_view_assistant.ipynb` discovers Oracle views and provides a guarded natural-language interface for approved aggregate queries.

Create and install the project environment in PowerShell:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

In VS Code, open a notebook, select the kernel picker in the top-right, choose **Python Environments**, then choose the interpreter at `.venv\Scripts\python.exe`. Run the notebook from top to bottom. Source CSV files are read-only inputs; cleaning options produce in-memory results and do not overwrite them.

The model notebook uses `AE` alone as a transparent baseline to align with the Oracle scheduled cost procedure. It predicts a survey-inferred binary poor flag from a proxy, not the official poverty formula. The category-code mapping must be checked against the NISR codebook, and held-out-cluster performance should be reviewed before any use.

Before using the Gemini notebook, run `sql files/04_create_analysis_view.sql` as `EICV7` in `XEPDB1`, after loading `EICV7_POVERTY`. It creates `EICV7_ANALYSIS_V`, a restricted view containing province and urban/rural categories, household-size measures, survey weight, and recorded poverty code; it excludes household/cluster identifiers and consumption amounts. The notebook allowlists this view by default and only generates parameterized aggregate queries, suppressing groups with fewer than five household rows.

The Gemini notebook loads `ORACLE_DSN`, `ORACLE_USER`, `ORACLE_PASSWORD`, and `GEMINI_API_KEY` from the project-root `.env` file (or process environment). Add `GEMINI_API_KEY=your_gemini_api_key` to `.env`; `.env` is ignored by `.gitignore`, so do not commit it. The notebook uses Google's `google-genai` SDK and defaults to `gemini-3.5-flash-lite`, a stable model with free-tier pricing; set `GEMINI_MODEL` to another supported model if desired. It passes the key explicitly to the SDK and uses stateless Interactions (`store=False`). Questions and the approved-view schema are sent to Gemini; aggregate results (not household-level rows) are sent by default. Set `GEMINI_SEND_AGGREGATES=false` to keep aggregates local. The notebook builds parameterized, read-only aggregate SQL from a structured, validated plan; it does not execute SQL text generated by the model. HTTP 401 means the API key is invalid; HTTP 404 means the selected model is unavailable; HTTP 429 indicates a rate or quota limit.

## Optional Oracle cost job

`sql files/03_schedule_linear_cost.sql` creates a table for cost history, a procedure that fits a one-feature least-squares model (`AE` to the inferred poor flag) and calculates MSE, then schedules it every 10 minutes. Run it as `EICV7` in `XEPDB1` after loading `EICV7_POVERTY`. The schema needs `CREATE PROCEDURE`, `CREATE TABLE`, quota on its tablespace, and `CREATE JOB`; a DBA can grant `CREATE JOB` in `XEPDB1`. Running the script starts the job. It logs one row per run, so monitor the log table. For this static survey extract, the logged parameters and cost repeat unless the source data changes. The schedule is not an on-change trigger.

## Install and run the CSV loader

Requires Python 3.9+ and access to an Oracle database. Install the Oracle driver:

```powershell
python -m pip install -r requirements.txt
```

Set connection information as environment variables (do not put credentials in the script):

```powershell
$env:ORACLE_DSN = "db-host:1521/service"
$env:ORACLE_USER = "your_schema"
$env:ORACLE_PASSWORD = "your_password"
python transform.py
```

By default, the loader reads `.\csv`. Options:

```powershell
python transform.py --inspect
python transform.py --input C:\data\eicv7\csv --inspect
python transform.py --replace
python transform.py --batch-size 500
```

`--inspect` validates and profiles the files without requiring the Oracle driver or a database connection. Existing destination tables are not overwritten unless `--replace` is supplied.

Example analysis query:

```sql
SELECT h.PROVINCE,
       p.QUINTILE,
       COUNT(*) AS HOUSEHOLDS,
       SUM(p.POP_WT) AS ESTIMATED_POPULATION
FROM EICV7_POVERTY p
JOIN EICV7_HOUSEHOLD h ON h.HHID = p.HHID
GROUP BY h.PROVINCE, p.QUINTILE
ORDER BY h.PROVINCE, p.QUINTILE;
```
