# Agricultural Production Management System – Rwanda

**INSY 8311 PL/SQL Final Project · MUTIMURA Danny (29643) · Group E · Oracle XE 21c**

Agronomists only see crop data in yearly NISR reports, and farm records (harvest, sales, losses) are kept on paper.
This system loads **5 years of official NISR survey data (2021–2025)** into Oracle, enforces the farm-record rules in
PL/SQL, raises alerts automatically, answers 5 questions, **predicts 2026 production** and has a local **AI assistant**.
DEMO VIDEO: https://www.loom.com/share/3899ced6c33e48fab4c0f60715cff546
---

## Get everything running (step by step)

**1. Install** (once)
- Oracle Database XE 21c and SQL Developer. As `SYS` in `XEPDB1`, create the project user:
  ```sql
  CREATE USER danny IDENTIFIED BY "<password>" QUOTA UNLIMITED ON users;
  GRANT CONNECT, RESOURCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER, CREATE SEQUENCE TO danny;
  ```
- Python 3.12, then in a terminal in this folder: `pip install -r requirements.txt`
- Ollama (ollama.com), then: `ollama pull qwen2.5:3b` (the AI model, ~2 GB)

**2. Tell the scripts your database password** (each new terminal; it is never saved in the code)
```powershell
$env:AGRI_DB_PASSWORD = "<danny's password>"
```

**3. Build the database and load the data** (about 2 minutes)
```powershell
powershell -ExecutionPolicy Bypass -File .\build_all.ps1
```
It creates the tables, packages and triggers, loads and cleans the 57,838 NISR rows, makes the 2026 forecasts and runs
all tests. Results are in `logs\`. Run it again any time to reset to a clean state.

**4. Allow the database to call the AI** (once, as SYS)
In SQL Developer connect as `SYS` (role **SYSDBA**, service `xepdb1`), open `sql/00_optional_sys_setup.sql`, press **F5**.

**5. Use the system** – pick one:
- **Web page:** run this command
```powershell
$env:AGRI_DB_PASSWORD = "<your danny password>"
.venv\Scripts\python.exe web\app.py
```
then open **http://127.0.0.1:5000**. Choose a user at the top right and an action on the left.
- **SQL Developer:** open `sql/menu.sql` and press **F5**. Pop-ups ask for your user id, an option number and the details.

Test users: **1** admin · **2** agricultural officer · **3**, **5** data entry · **4** inactive officer (always blocked).

**6. Optional:** open `notebook/analysis.ipynb` (charts, findings, AI examples). `docs/DEMO_GUIDE.md` is a 10-minute demo script.

---

## How it works

![ERD](docs/ERD.png)

| Part | What it does | File |
|---|---|---|
| **Database** | 21 tables, 39 foreign keys, 36 CHECK constraints | `sql/01_create_tables.sql` |
| **Roles & access** | Every action checks the user exists, is ACTIVE and the role has the permission; refusals are logged | `sql/03_security_pkg.sql` |
| **Business rules** | Farmer, plot and crop must exist; quantities > 0; harvest after planting; loss ≤ harvest; sold + lost ≤ harvest | `sql/04_ops_pkg.sql` |
| **Data cleaning** | Staging → PL/SQL checks → clean tables, using BULK COLLECT and FORALL; every rejected row kept with its reason | `sql/05_etl_pkg.sql` |
| **Automatic actions** | 8 triggers: loss > 20% ⇒ alert + FLAGGED, yield filled in, farmer totals, yield-drop alerts, last admin protected… | `sql/06_triggers.sql` |
| **History** | 6 audit triggers record who, what (old/new) and when | `sql/06_triggers.sql` |
| **Answers & prediction** | Views for Q1–Q5; 2026 forecast with moving average vs linear trend, best method per series, drop warnings | `sql/07_views.sql`, `sql/08_analytics_pkg.sql` |
| **Interface** | One procedure per action, used by the web page and the SQL Developer menu | `sql/09_ui_pkg.sql`, `web/`, `sql/menu.sql` |
| **AI** | Ollama model on this PC; reads only views, never changes data | `sql/11_ai_pkg.sql`, `python/ask_system.py` |

**Roles:** DATA_ENTRY records farmers, plots, harvests, sales, storage, losses · AGRI_OFFICER verifies records, reviews
alerts, reads reports, runs forecasts · ADMIN manages users and data loading, reads history.

**Errors** are clear PL/SQL messages: `-20001..-20007` access, `-20010..-20022` business rules, `-20030` ETL,
`-20050` AI unavailable.

**PL/SQL features used:** procedures, functions, cursors, 6 packages, 14 triggers (4 compound), custom exceptions,
BULK COLLECT + FORALL, savepoints, autonomous transactions.

---

## Data

NISR *Seasonal Agricultural Survey* tables 2021–2025 (5 public Excel files in `data/`). The proposal named the SAS 2021
micro-data; the 2021–2025 tables are used because 5 years are needed for trends and prediction.

| Rows read | Loaded clean | Rejected (kept with reason) |
|---|---|---|
| 57,838 | 34,472 (59.6%) | 23,366: totals and sub-totals 8,652 · repeated sub-tables 8,736 · crops outside the list 4,545 · empty cells 1,364 · other 69 |

![ETL](docs/charts/00_etl_rejections.png)

## Results

| Question | Answer (2025) | Chart |
|---|---|---|
| Q1 Top crops per district | Roots, tubers and bananas lead almost every district; Nyabihu is the biggest producer (Irish potato, 210,920 MT) | [chart](docs/charts/01a_top_crop_count.png) |
| Q2 Highest post-harvest loss | Nyagatare has the highest estimated loss rate; paddy rice loses most (about 1.9%) | [chart](docs/charts/02_loss_rates.png) |
| Q3 Fertilizer vs yield | Strong gain for Irish potato and maize, moderate for climbing beans | [chart](docs/charts/03_fertilizer_vs_yield.png) |
| Q4 Sold / stored / lost | 57% sold in 2025 (42.4% in 2023); less than 1% reported lost | [chart](docs/charts/04_sold_stored_lost.png) |
| Q5 Lowest yields | Nyarugenge, Ruhango, Kayonza (about 86–88% of the national average) | [chart](docs/charts/05_yield_index.png) |

**3 findings**
1. **Fertilizer pays for Irish potato and maize:** about 6,500 vs 3,400 kg/ha for potato, and 1,740 vs 1,320 kg/ha for maize,
   where most farmers use fertilizer vs where few do.
2. **Farmers sell more:** the sold share rose from 42% (2023) to 57% (2025); reported losses stay under 1%.
3. **Low-yield districts are clear:** Nyarugenge, Ruhango and Kayonza are the first places for extension visits.

**Prediction:** for 1,011 district × crop series, both methods are tested on 2025. Median error: moving average 18.0% / 14.7%,
linear trend 16.6% / 15.7% (Season A / B). Each wins about half the series, so each series uses its better method.
A forecast ≥ 15% below 2025 creates a **FORECAST_DROP** alert for officers (48 alerts).

![Forecast](docs/charts/06_forecast.png)

## Screenshots

| | |
|---|---|
| ![](docs/screenshots/sql_developer.png) | ![](docs/screenshots/etl_report.png) |
| ![](docs/screenshots/role_tests.png) | ![](docs/screenshots/rule_tests.png) |
| ![](docs/screenshots/triggers_history.png) | ![](docs/screenshots/ai.png) |

## Folders

`sql/` database code (run order in `sql/00_build_schema.sql`) · `python/` data reshaping, AI, ERD and report scripts ·
`web/` web page · `notebook/` analysis · `data/` NISR files · `etl/` SQL*Loader file · `docs/` ERD, charts, report
(`Final_Project_Report_29643_Mutimura_Danny.pdf`), screenshots · `logs/` output of the last build.
