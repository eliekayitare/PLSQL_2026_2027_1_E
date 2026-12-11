# ColdWatch - beef freshness monitoring in Oracle PL/SQL

**INSY 8311 Database Development with PL/SQL - final project**
Student: **Djamaladine Salim**, ID **25962** - Interface: **Option A, a Python Streamlit website**

## The problem

Spoiled beef can look and smell normal for hours, and a butchery cannot measure bacteria (TVC) on the spot. So unsafe beef gets sold and good beef gets thrown away. ColdWatch stores electronic-nose (gas sensor) readings for each beef batch. It estimates the TVC, puts the beef in a class (EXCELLENT, GOOD, ACCEPTABLE, SPOILED), raises alerts, and makes the database decide who may sell, approve or dispose of a batch.

| Role | What the role can do |
| --- | --- |
| ADMIN | create users and sites, set users ACTIVE/INACTIVE, change roles, run the data load, train the prediction model |
| TECHNICIAN | register and calibrate e-nose devices, set device status, submit readings |
| BUTCHER | register batches at their own site, start/stop monitoring, record sales, acknowledge alerts |
| INSPECTOR | approve ACCEPTABLE sales, quarantine, release, dispose, close alerts with a note |

## Dataset

- **e-nose based Beef Quality Classification Dataset (4 classes)**, Surjith S and Alex Raj S M, Mendeley Data, 2025, V1
- Link: https://data.mendeley.com/datasets/n8mc3nspfn/1 - DOI **10.17632/n8mc3nspfn.1** - licence **CC BY 4.0**
- File `data/raw/beef_quality_4_classes.csv`: **20,815 rows**, one beef sample measured every minute for 1,735 minutes: temperature, humidity, 8 MQ gas sensors (raw ADC 0-4095), class 1-4 and the laboratory TVC (log CFU/g).
- `data/test/bad_rows.csv` is **TEST data, not real readings**: 10 made-up rows with one bad row for each load check.
- `data/clean/` is the **cleaned data exported from Oracle** after the load (`py notebook/export_clean_data.py`): `beef_quality_clean.csv` = the 17,162 kept rows of SENSOR_READINGS with their quality flag (OK, SENSOR_ZERO, SPIKE); `beef_quality_rejects.csv` = the 3,653 rows of LOAD_REJECTS with the reason. The cleaning itself is done by `pkg_load` in PL/SQL.

## What is inside

| Part | Where |
| --- | --- |
| 21 tables (15 business, 4 support, 2 external) with named `pk_` / `fk_` / `uq_` / `ck_` constraints | `sql/01_tables/`, ER diagram `docs/erd.png`, UML and star schema in `docs/diagrams/` |
| Load: external table -> staging -> `pkg_load.run_load` (cursor, BULK COLLECT LIMIT 1000, FORALL), rejects kept with a reason in `LOAD_REJECTS`, load report | `sql/03_packages/06_pkg_load.*` |
| 10 business rules R1-R10, thresholds in `pkg_rules`, named exceptions in `pkg_errors`, role check `pkg_security.check_access` in every procedure | `sql/03_packages/` |
| One package per role: `pkg_admin`, `pkg_technician`, `pkg_butcher`, `pkg_inspector` | `sql/03_packages/` |
| 7 triggers (classify, quality, alert, freshness, totals, block unsafe sale, decision status) + 5 audit triggers writing `AUDIT_LOG` | `sql/04_triggers/` |
| 7 questions as views `v_q1` ... `v_q7`, findings printed by `pkg_report.findings` | `sql/05_views/`, `sql/03_packages/11_pkg_report.*` |
| Prediction: time trend vs sensor regression, same test minutes, lower MAE wins (`pkg_predict`) | `sql/03_packages/05_pkg_predict.*` |
| Ask ColdWatch: read-only schema `AI_READER_PY` that can only SELECT the `v_ai_*` views and asks a local Ollama model | `sql/06_ai/pkg_ai.sql`, `sql/03_packages/12_pkg_assistant.*` |
| Streamlit website (login + 7 pages: cards, charts, a chat) that only calls PL/SQL and reads views; look in `.streamlit/config.toml` | `app/` |
| Rule tests; sample batches (`reset_batches.sql`) | `sql/07_tests/`, `sql/02_seed/` |
| Report, proposal, charts, notebook | `docs/`, `notebook/` |

## Requirements

- Oracle Database 21c XE (pluggable database `XEPDB1` on `localhost:1521`) and SQL Developer
- Python 3.11 or newer
- Ollama (https://ollama.com) with the model `gemma3:4b` (`ollama pull gemma3:4b`) - only for the Ask page

## Install and run

1. Create the folder `C:\coldwatch_py_data` and copy into it `data\raw\beef_quality_4_classes.csv` and `data\test\bad_rows.csv`.
2. In SQL Developer connect as **SYS (SYSDBA)** to service **XEPDB1**, open `sql\install_all.sql` and press **F5**. It builds everything (about 1 minute): schemas `COLDWATCH_PY` and `AI_READER_PY`, directory `COLDWATCH_PY_DATA`, tables, seed data, packages, triggers, views, loads the CSV, trains the prediction and creates the sample batches. The last list it prints (invalid objects) must be empty. It can be run again at any time; it only drops and rebuilds `COLDWATCH_PY` and `AI_READER_PY`.
3. Install the Python packages and start the website:

```powershell
py -m pip install -r app\requirements.txt
py -m streamlit run app\app.py
```

4. Open http://localhost:8501 and log in.

### Settings

Names, passwords, the data folder and the Ollama model are set once in `sql/00_config.sql`. The website and the notebook read the database connection from environment variables; if they are not set, the local course install values below are used.

| Variable | Default (local install) |
| --- | --- |
| `CW_DB_USER` | `coldwatch_py` |
| `CW_DB_PASSWORD` | `ColdWatchPy2026` |
| `CW_DB_DSN` | `localhost:1521/XEPDB1` |

These are test passwords for a local database only; change them in `00_config.sql` and in the variables for any other use.

### Users (password `Demo#2026` for all)

| Username | Role | Site |
| --- | --- | --- |
| salim_admin | ADMIN | - |
| salim_technician | TECHNICIAN | - |
| salim_butcher | BUTCHER | KIM-01 |
| salim_butcher2 | BUTCHER | NYA-01 |
| salim_inspector | INSPECTOR | - |
| salim_inspector2 | INSPECTOR | - |

## Tests

- `sql/07_tests/test_rules.sql` (as COLDWATCH_PY) breaks every rule once and prints PASS/FAIL. Result on a fresh install: **21 of 21 PASS** (R1, R2, R3, R4, R4b, R5a-c, R6, R7a-c, R8a-b, R9a-b, R10a-c, login, unknown id).
- `sql/show_tables.sql` (as COLDWATCH_PY) lists every table with its number of rows, the first cleaned readings and the rejected rows by reason. `py notebook/export_clean_data.py` writes the cleaned rows and the rejected rows to `data/clean/`.
- `sql/02_seed/reset_batches.sql` (as COLDWATCH_PY) puts the five sample batches B-0001 ... B-0005 back to their starting state. Run it before and after the tests.

## Results (from the views, on the real data)

- Load: 20,815 rows read, 17,162 loaded, 3,653 rejected (3,652 exact duplicates, 1 failed temperature/humidity read); 2,831 kept with SENSOR_ZERO and 452 with SPIKE.
- Q1: at about 31.7 C the beef was EXCELLENT for 245 minutes, GOOD from minute 246, ACCEPTABLE from minute 435 and SPOILED from minute 626 (about 10.4 hours).
- Q2: MQ135 follows the TVC best (correlation 0.874); MQ2 the least (-0.356).
- Q4: humidity barely changes between classes (correlation with TVC -0.085), so humidity alone cannot tell fresh from spoiled beef.
- Prediction (trained on minutes 1-1214, tested on 1215-1735): sensor regression `TVC = 3.4627 + 0.007705 x MQ135` MAE 0.383, RMSE 0.466 (active) vs time trend MAE 1.143, RMSE 1.195.

The full report with charts is `docs/report.pdf`. `notebook/analysis.ipynb` reads only the views and redraws the charts into `docs/charts/`; `notebook/make_report.py` rebuilds the PDFs from the views (the report includes all the diagrams below).

## Design diagrams

The ER diagram is `docs/erd.png`; the other diagrams are pictures in `docs/diagrams/`. They were drawn with PlantUML and describe what the code does.

| Diagram | File | What it shows |
|---|---|---|
| ER diagram (crow's-foot) | `docs/erd.png` | all 21 tables with every column, PK / FK / UK and the 30 foreign keys, taken from the data dictionary |
| Star schema | `docs/diagrams/star_schema.png` | SENSOR_READINGS as the fact table, class / session (batch, site, device) / load run / time as dimensions, and the views that read it |
| Use case diagram | `docs/diagrams/use_case.png` | the 4 roles and their actions from ROLE_PERMISSIONS, with the rule checks as include / extend |
| Activity diagram (swimlanes) | `docs/diagrams/activity_batch.png` | the life of one batch: Butcher, Technician, Inspector and Oracle lanes |
| State machine | `docs/diagrams/state_batch.png` | the 5 batch statuses and what moves a batch between them |
| Sequence: a live reading | `docs/diagrams/sequence_reading.png` | the package call and the 5 reading triggers in their FOLLOWS order |
| Sequence: Ask ColdWatch | `docs/diagrams/sequence_ask.png` | a question from the chat to pkg_assistant, pkg_ai, the v_ai_* views and Ollama |
| Component / deployment | `docs/diagrams/architecture.png` | Streamlit, the two schemas, the data directory and Ollama on one laptop |



## The website

| Page | What you see and do |
| --- | --- |
| Log in (app.py) | a login card (`pkg_security.login`; an inactive user is refused, rule R1), then a welcome menu with one tile per page |
| 1 Dashboard | four key numbers; one coloured card per batch (class, TVC, a bar filling up towards SPOILED, minutes left, device); the TVC of every batch reading by reading on the class colour bands; batches by class (donut); "sell or act first" (Q5); the open alerts |
| 2 Batches | pick a batch and see its card and its decision timeline. Butcher tabs: Sell, Monitoring (start/stop with a device), New batch. Inspector tabs: Approve sale, Quarantine / release, Dispose |
| 3 Readings | technician form (climate + 8 gas sensors) next to the live TVC chart of the batch, where each dot is coloured by its quality flag (OK, SPIKE, SENSOR_ZERO); a Devices tab with one card per e-nose (calibrate, set ACTIVE/FAULTY, register new) |
| 4 Alerts | alert cards coloured by severity with a filter (open, acknowledged, closed, all); the butcher acknowledges and the inspector closes with a note on the card itself; alerts by type chart (Q6) |
| 5 Insights | one tab per subject: the findings as numbered cards, Q1 to Q7 each with key numbers and a chart, and a Prediction tab with the two methods side by side (winner marked) and their lines drawn over the real TVC |
| 6 Ask ColdWatch | a chat: type a question or click a suggestion. Answers about ColdWatch come from the `v_ai_*` views and show where they came from (the view and the number of rows); anything else gets a polite refusal |
| 7 Admin | tabs: Users (cards with Set ACTIVE/INACTIVE and Change role, Create a user), Data and model (run the real or test load, train and compare the methods, load run cards), History (the last 40 AUDIT_LOG rows) |

Every button calls a PL/SQL procedure through `app/db.py`, and every table and chart reads a view (its name is written under it). After an action the page refreshes and shows PL/SQL's result under the title: a red box with PL/SQL's error word for word (for example `ORA-20020: Batch B-0005 is SPOILED (TVC 6.85). It cannot be sold (rule R7).`) or a green box with the success message. The Python code holds no business rule; hiding a button is only for comfort, the database checks every call. Open the pages from the menu on the left: typing a page's address in the browser starts a new session and asks you to log in again.

## Screenshots

`docs/screenshots/` holds real screenshots of the running system (SQL*Plus output and pages of the website):

| Files | What they show |
|---|---|
| 01 | the ER diagram |
| 02-03 | keys and checks of every table; the load report |
| 04-05 | rule errors R4, R7, R8; inactive user R1 and wrong role R2 |
| 06-07 | the triggers fired by one reading; the history in AUDIT_LOG |
| 08-09 | answers Q1-Q7 and the findings; the two prediction methods |
| 10-12 | AI_READER_PY can only read; a rule change in `pkg_rules` (spike limit 50% to 30%); 21 of 21 rule tests PASS |
| 13-16 | website: login, inactive user refused (R1), welcome menu, dashboard |
| 17-19 | website: red box R4, green box (reading saved), red box R7 |
| 20-24 | website: alerts, Insights findings and prediction, Ask ColdWatch, Admin |

## Reference

Surjith S, Alex Raj S M (2025). *e-nose based Beef Quality Classification Dataset (4 classes)*. Mendeley Data, V1. DOI 10.17632/n8mc3nspfn.1. CC BY 4.0.
