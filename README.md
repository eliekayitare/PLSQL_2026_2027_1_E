# 🚦 Road Safety and Accident Analysis Management System (RSAMS)

**Student:** Jarwin Worquie Monboe (26233) · **Course:** Database Development with PL/SQL – Final Project
**Branch:** `26233_jarwin_monboe_project` · **Database:** Oracle Database 21c XE (PDB `XEPDB1`)

RSAMS turns the UK Department for Transport's road-safety data for 2025 into an Oracle database. It loads the data, keeps it clean and secure, answers road-safety questions, forecasts next month's collisions and lets users ask questions in plain English.
All business logic is written in **PL/SQL**. Python is used only for charts, the prediction model and the website.

| | |
|---|---|
| **Dataset** | UK DfT *Road Safety Open Data* 2025: https://www.gov.uk/government/statistical-data-sets/road-safety-open-data |
| **Size** | 3 files, **413 356 rows**: 101 525 collisions + 183 948 vehicles + 127 883 casualties (more than the 10 000 required) |
| **Loaded** | 101 523 collisions · 183 944 vehicles · 127 881 casualties (8 rows rejected with reasons, 26 values cleaned, 4 rows flagged) |
| **Interface** | Option A: Streamlit website (`app/`), every action calls a PL/SQL package |
| **AI** | "Ask your system" chatbot: local Ollama model (`qwen2.5`) over read-only views |

---

## 1. Screenshots

**"Ask your system" chatbot.** The answer is computed from the read-only views; 364 pedestrians killed matches the raw data.
![Chatbot](docs/screenshots/05_chatbot.png)

**Data Officer.** A PL/SQL business rule rejects a location outside Great Britain (`ORA-20012`).
![Data officer rule error](docs/screenshots/06_officer_rule_error.png)

**Administrator.** Users, roles and access; `analyst2` is inactive and cannot log in.
![Admin users](docs/screenshots/07_admin_users.png)

| Dashboard (analyst) | Q1: areas with most collisions |
|---|---|
| ![](docs/screenshots/01_dashboard_analyst.jpg) | ![](docs/screenshots/02_q1_areas.jpg) |
| **Q3: factors (speed limit)** | **Forecasts and model comparison** |
| ![](docs/screenshots/03_q3_factors.jpg) | ![](docs/screenshots/04_forecasts.jpg) |

The charts from the analysis notebook are in [`reports/figures/`](reports/figures).

---

## 2. Setup (Windows)

**You need:** Oracle Database 21c XE (any 19c+ also works), plus internet for the first Python/Ollama install.
Each step is a double-click on a file in `tools\`. Every step writes a log to `logs\`.

| Step | File | What it does |
|---|---|---|
| 1 | `tools\check_env.bat` | Checks for Oracle, sqlplus, Python, Git and Ollama, and the free disk space |
| 2 | `tools\setup_data.bat` | Unzips the 3 CSVs from `data\raw\` into `C:\rsams_data` (read by the external tables) |
| 3 | `tools\build_database.bat` | Asks for the SYSTEM password (or press Enter to use Windows login) and **one project password**. It creates the DB accounts, the schema, packages, triggers, views and app users, then runs the **ETL** (~1 min). It writes the git-ignored `.env` |
| 4 | `tools\setup_python_ai.bat` | Installs Python 3.12, `requirements.txt` (in `%USERPROFILE%\rsams_venv`), Ollama and the model |
| 5 | `tools\load_predictions_and_test.bat` | Stores the forecasts through `PKG_PREDICTION` and runs the **26 demo tests** |
| 6 | `tools\run_app.bat` | Starts the website at **http://localhost:8501** |
| – | `tools\run_notebooks.bat` | Opens Jupyter on `notebooks\` |

**Manual alternative (SQL Developer):**
1. As SYSTEM on `XEPDB1`, run `sql/00_setup_users.sql`.
2. As RSAMS, open `sql/run_all.sql` and press F5.
3. Run `sql/15_predictions_data.sql`, then `sql/16_demo_tests.sql`.

The scripts prompt for every password; no password is stored in the repository (see `.env.example`).

**Application users** (all use the project password chosen in step 3):

| Username | Role | Purpose |
|---|---|---|
| `jmonboe` | ADMIN | manages accounts, roles and access |
| `officer1` | DATA_OFFICER | imports data, checks records, fixes wrong information |
| `analyst1` | ANALYST | trends, reports, high-risk areas, forecasts |
| `analyst2` | ANALYST (**inactive**) | shows that inactive accounts are blocked (Rule 6) |

---

## 3. Architecture

```
CSV (DfT) ──► EXT_* external tables ──► STG_* staging ──► PKG_ETL (BULK COLLECT · validate · FORALL SAVE EXCEPTIONS)
                                                              │                 └──► ETL_REJECTS (reason for every bad row)
                                                              ▼
              COLLISIONS ◄─FK─ VEHICLES ◄─FK─ CASUALTIES   + 9 lookup tables (3NF)
                    │  triggers: guard · calculated fields · counters · alerts · audit
                    ▼
   PKG_SECURITY · PKG_DATA_OPS · PKG_ADMIN · PKG_ANALYST · PKG_PREDICTION · PKG_CHAT · PKG_ERR
                    │                                         │
       RSAMS_APP (EXECUTE on packages only)        RSAMS_AI (SELECT on V_AI_* read-only views only)
                    │                                         │
        Streamlit website (app/)  ◄──────────────►  Ollama chatbot (app/ai.py)
                    ▲
        Python notebooks (EDA · charts · prediction → stored back through PKG_PREDICTION)
```

**Three database accounts (least privilege)**

| Account | Can do | Used by |
|---|---|---|
| `RSAMS` | owns all objects | build scripts, notebooks |
| `RSAMS_APP` | `EXECUTE` on the 7 packages, **no table access** | website. Every click goes through the PL/SQL checks |
| `RSAMS_AI` | `SELECT` on the 10 `V_AI_*` views (`WITH READ ONLY`) | chatbot. It cannot see base tables or change anything |

### Data model (21 tables)

```mermaid
erDiagram
  ROLES ||--o{ APP_USERS : has
  POLICE_FORCES ||--o{ COLLISIONS : records
  LOCAL_AUTHORITIES ||--o{ COLLISIONS : "located in"
  SEVERITY_LEVELS ||--o{ COLLISIONS : severity
  SEVERITY_LEVELS ||--o{ CASUALTIES : severity
  ROAD_TYPES ||--o{ COLLISIONS : ""
  LIGHT_CONDITIONS ||--o{ COLLISIONS : ""
  WEATHER_CONDITIONS ||--o{ COLLISIONS : ""
  ROAD_SURFACES ||--o{ COLLISIONS : ""
  COLLISIONS ||--o{ VEHICLES : involves
  VEHICLE_TYPES ||--o{ VEHICLES : type
  VEHICLES ||--o{ CASUALTIES : "(collision, vehicle_ref)"
  COLLISIONS ||--o{ CASUALTIES : has
  ETL_RUNS ||--o{ ETL_REJECTS : logs
  POLICE_FORCES ||--o{ PREDICTIONS : forecast
  POLICE_FORCES ||--o{ RISK_ALERTS : about
```
Other tables: `LOOKUP_CODES` (generic code lists), `AUDIT_LOG`, `MODEL_EVALUATIONS`, `CHAT_LOG`, and the staging tables `EXT_*` / `STG_*`.
Constraints: PK on every table, 20+ FKs, CHECK (coordinates inside Great Britain, valid speed limits, time HH:MI, ages 0–110, Y/N flags…), UNIQUE (`collision_index`, `(collision, vehicle_reference)`, `(collision, casualty_reference)`), NOT NULL on all required fields.

---

## 4. Business rules (all enforced in PL/SQL)

| # | Rule (from the proposal) | Where it is enforced | Error |
|---|---|---|---|
| 1 | Each collision has a unique ID | PK + `PKG_DATA_OPS.add_collision` + ETL duplicate check | `ORA-20011` |
| 2 | A vehicle must belong to an existing collision | FK + `add_vehicle` + ETL orphan check | `ORA-20013` |
| 3 | A casualty must belong to an existing collision (and vehicle) | composite FK + `add_casualty` + ETL | `ORA-20013` |
| 4 | Vehicle reference unique inside one collision | UNIQUE + `add_vehicle` + ETL | `ORA-20011` |
| 5 | Only authorised users can import, update or delete | `PKG_SECURITY.require_role` in **every** procedure + guard triggers block direct DML | `ORA-20003` / `20005` |
| 6 | Inactive users cannot perform operations | account re-read on every call; login refused | `ORA-20002` |
| 7 | Bad source rows rejected and logged | `PKG_ETL` → `ETL_REJECTS` (source line, key, reason, raw values) | – |
| 8 | Every change is audited, the audit cannot be changed | audit triggers + `trg_audit_log_immutable` | `ORA-20030` |
| + | Location inside GB, valid speed limit, no future date, reason required for corrections and deletes, vehicle with casualties cannot be deleted, last admin cannot be removed, 5 wrong passwords lock the account | `PKG_DATA_OPS`, `PKG_ADMIN`, `PKG_SECURITY` | `ORA-20012/14/20/02` |

Custom exceptions live in **`PKG_ERR`** (`-20001` … `-20050`). Each one gives a clear message such as
`ACCESS DENIED: Role ANALYST is not allowed to do this. Required role: DATA_OFFICER.`

---

## 5. PL/SQL components

| Package | Main contents |
|---|---|
| `PKG_ERR` | named exceptions + `raise_error` with readable prefixes |
| `PKG_SECURITY` | `login`/`logout` (salted SHA-256, account lock after 5 failures), `require_role`, `audit_event` (autonomous) |
| `PKG_ETL` | `stage_all`, `load_collisions/vehicles/casualties` (**BULK COLLECT LIMIT 5000 + FORALL SAVE EXCEPTIONS**), `run_full_load`, `print_run_summary` |
| `PKG_DATA_OPS` | add / correct / verify / delete collisions, vehicles and casualties, validation functions, `print_unverified` (explicit cursor), `run_etl` |
| `PKG_ADMIN` | `bootstrap_admin`, `create_user`, `assign_role`, `set_active`, `reset_password`, `list_users`, `get_audit_log` |
| `PKG_ANALYST` | `q1_top_areas` … `q6_weather_surface`, `high_risk_areas` (risk score function), `kpis`, alerts, `print_question` (DBMS_SQL formatted output) |
| `PKG_PREDICTION` | `save_prediction` (MERGE + validation), `save_evaluation`, `forecast_status`, `print_forecast_warnings` |
| `PKG_CHAT` | `validate_ai_sql` (the guard for AI-generated SQL), `log_question`, `get_history` |

**Triggers (17, in 11 groups)** (`sql/05_triggers.sql`):

| Trigger | Type | Purpose |
|---|---|---|
| `trg_collisions_guard`, `trg_vehicles_guard`, `trg_casualties_guard` | statement, BEFORE DML | **block** changes without a logged-in, active DATA_OFFICER |
| `trg_collisions_biu` | row, BEFORE INS/UPD | **calculated fields**: year, month, day of week, hour, weekend, dark; resets verification after a correction |
| `trg_vehicles_biu`, `trg_casualties_biu`, `trg_app_users_biu` | row | who/when stamping, normalisation |
| `trg_collisions_audit`, `trg_vehicles_audit`, `trg_casualties_audit`, `trg_app_users_audit` | row, AFTER | **audit**: old → new values, role/status/password changes |
| `trg_vehicles_count_sync`, `trg_casualties_count_sync` | row, AFTER INS/DEL | **status/balance**: keep `number_of_vehicles/casualties` correct |
| `trg_casualties_fatal_alert` | row, AFTER | **alert** when a fatal casualty is recorded |
| `trg_predictions_alert` | row, BEFORE INS/UPD | sets `exceeds_threshold`; **alert** when the selected model's forecast crosses the threshold |
| `trg_etl_runs_reject_rate` | row, AFTER UPD | **alert** if an ETL run rejects more than 1 % of rows |
| `trg_audit_log_immutable` | statement, BEFORE UPD/DEL | **audit log is append-only** |

---

## 6. Big-data pipeline (ETL)

The data was profiled first in `notebooks/01_eda_profiling.ipynb`. The official data is clean: no duplicates or orphans. The pipeline therefore deals with the problems that are really there, and it also guards against duplicates when the load is run again:

| Problem | Rows | Action |
|---|---|---|
| collision without latitude/longitude | 2 | REJECTED `MISSING_LOCATION` |
| vehicles / casualties of those collisions | 4 / 2 | REJECTED `ORPHAN_VEHICLE`, `ORPHAN_CASUALTY` |
| driver age 0–4 | 25 | CLEANED (set to NULL) |
| engine capacity 48 000 cc | 1 | CLEANED |
| more than 20 casualties in one collision | 4 | FLAGGED (kept, to review) |
| DfT code `-1` = "data missing" | 401 966 values | stored as NULL, counted per run |
| 2 new 2025 ONS district codes (Barnsley, Sheffield) | 1 202 | added to the lookup so they are **not** wrongly rejected |

Run on Oracle XE (laptop i7-8550U): **413 356 rows in 62 seconds**.

---

## 7. Analysis: answers to the 6 questions

Notebook: `notebooks/02_answers_charts_findings.ipynb` (charts in `reports/figures/`). The same queries are available in the website and as `PKG_ANALYST.q1…q6`.

| Question | Answer (2025) |
|---|---|
| Q1 Areas | Metropolitan Police records the most collisions (20.4 %, 20 692); Birmingham is the busiest local authority (2 307) |
| Q2 Months | November has the most collisions (9 186, 306 per day), February the fewest (7 155); 17:00 on weekdays is the peak hour |
| Q3 Factors | speed limit, rural roads, darkness without lighting and junction type drive **severity** |
| Q4 Vehicles | cars are 67 % of vehicles (123 211); heavy goods vehicles of 7.5 t or more (6.3 %) and motorcycles over 500cc (5.8 %) are the types most often in a fatal collision, against 1.2 % for cars |
| Q5 Severity | 1 538 killed · 27 757 seriously injured · 98 586 slightly injured |
| Q6 Weather | most collisions happen in fine weather on dry roads; bad weather does not raise severity much |

### Three findings
1. **Speed and rural roads drive severity, not volume.** Rural roads have 34 % of collisions, but 2.71 % of them are fatal against 0.78 % in urban areas (3.5×). On 60 mph roads 3.70 % are fatal against 0.51 % on 20 mph roads (7.3×).
2. **Unlit roads at night are the deadliest light condition.** Only 5.6 % of collisions happen in darkness without street lighting, but 4.72 % of them are fatal against 1.21 % in daylight (3.9×).
3. **Motorcyclists and pedestrians are over-represented among the dead.** Motorcyclists are 11.7 % of casualties but 24.7 % of those killed. Pedestrians are 15.6 % of casualties but 23.7 % of deaths.

---

## 8. Prediction

`notebooks/03_prediction.ipynb` forecasts **weekly collisions per police force** for the next 4 weeks (1–28 Jan 2026).

| Model | MAE | RMSE | MAPE | |
|---|---|---|---|---|
| **Linear Regression** (lags, rolling means, bank holidays) | **7.05** | **11.69** | 23.0 % | ✅ selected |
| Random Forest (same features) | 7.67 | 12.37 | 24.7 % | |
| Last-observation baseline | 8.63 | 12.72 | 28.9 % | |

The models were tested walk-forward on the last 12 weeks of 2025. Linear Regression is 18 % better than the baseline.
The results are stored through `PKG_PREDICTION` in `PREDICTIONS` and `MODEL_EVALUATIONS`. When the selected model's forecast is above a force's warning threshold (its 75th-percentile week of 2025), `trg_predictions_alert` raises a `RISK_ALERTS` row. Current warnings: **Greater Manchester** and **Lancashire**, week of 22 Jan 2026.

---

## 9. AI interface – "Ask your system"

Website page **Ask your system 💬** and `notebooks/04_ask_your_system.ipynb`. It uses a free local model through **Ollama**, so no data leaves the PC.

1. The model only sees the columns of the views relevant to the question, plus worked examples.
2. Its SQL is checked by **`PKG_CHAT.validate_ai_sql`** in PL/SQL: SELECT only, no DML, DDL or PL/SQL, no dictionary or system objects, `V_AI_*` views only.
3. The query runs as **`RSAMS_AI`**, which has SELECT on read-only views and nothing else.
4. The answer is written only from the returned rows. With no rows, it says it has no data, and a question outside the data gets "The system's data does not answer that."
5. Every question, its SQL and the answer are logged in `CHAT_LOG`.

Ready-made question buttons use reviewed SQL, so the page still shows data if the model is offline.

---

## 10. Live demo script

* `sql/16_demo_tests.sql` runs 26 checks (all **PASS**): role and inactive-account checks, Rules 1–4, invalid values, counters, calculated fields, the fatal alert, the audit trail and the append-only audit log.
* Website: log in as each role. An analyst cannot see data-entry pages, and the PL/SQL refuses the action anyway if called directly.
  As `officer1`, add a collision, a vehicle and a casualty; then try a duplicate ID, a 35 mph limit or a location outside GB to see the errors. Check the audit trail as `jmonboe`.

---

## 11. Repository layout

```
sql/          00–16 build scripts, run_all.sql, fix_run.sql, after_load.sql
app/          streamlit_app.py · db.py (PL/SQL calls) · ai.py (chatbot)
notebooks/    01 EDA · 02 answers & findings · 03 prediction · 04 AI · rsams_data.py
reports/      report.pdf · figures/*.png · findings.txt
tools/        one-click Windows scripts (setup, build, run, logs)
data/raw/     original DfT zip files + data guide
docs/         screenshots
```
