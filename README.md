# 🚦 Road Safety and Accident Analysis Management System (RSAMS)

**Jarwin Worquie Monboe · 26233** · Database Development with PL/SQL, final project
Branch: `26233_jarwin_monboe_finalproject` · Database: Oracle 21c XE (pluggable DB `XEPDB1`)

🎥 **Demo video (4:53):** [docs/video/26233_jarwin_monboe_demo.mp4](docs/video/26233_jarwin_monboe_demo.mp4)

## What this project is

I took the UK government's road accident data for 2025 and built an Oracle database around it. It loads the data (and keeps track of bad rows), controls who can do what, logs every change, answers the 6 questions from my proposal, predicts next week's collisions per police force, and has a chatbot where you can ask questions in normal English.

All the rules and checks are written in **PL/SQL**. Python is only used for the charts, the prediction model and the website.

| | |
|---|---|
| Dataset | UK Department for Transport, *Road Safety Open Data 2025*: https://www.gov.uk/government/statistical-data-sets/road-safety-open-data |
| Raw size | 3 CSV files, **413 356 rows**: 101 525 collisions, 183 948 vehicles, 127 883 casualties |
| After loading | 101 523 collisions, 183 944 vehicles, 127 881 casualties (8 rows rejected, 26 values cleaned, 4 rows flagged, all logged with a reason) |
| Interface | Option A: a Streamlit website where every button calls a PL/SQL procedure |
| AI part | "Ask your system" chatbot using a free local model (Ollama, `qwen2.5:3b`) that can only read summary views |
| My extra | **Accident hotspot finder**: a pipelined PL/SQL function that finds the exact 1 km squares where crashes happen, shown on an interactive map (section 8b) |

---

## 1. Screenshots

**Chatbot.** I asked "How many pedestrians were killed?" and got 364, which I double-checked against the raw CSV.
![Chatbot](docs/screenshots/05_chatbot.png)

**Data Officer.** Trying to add a collision in Rwanda 😄. The PL/SQL rule rejects it (`ORA-20012`).
![Data officer rule error](docs/screenshots/06_officer_rule_error.png)

**Admin.** The users list. `analyst2` is set to inactive on purpose, to show that inactive accounts can't log in.
![Admin users](docs/screenshots/07_admin_users.png)

| Dashboard (analyst) | Q1: areas with the most collisions |
|---|---|
| ![](docs/screenshots/01_dashboard_analyst.jpg) | ![](docs/screenshots/02_q1_areas.jpg) |
| **Q3: factors (speed limit)** | **Forecasts and model comparison** |
| ![](docs/screenshots/03_q3_factors.jpg) | ![](docs/screenshots/04_forecasts.jpg) |

All the analysis charts are in [`reports/figures/`](reports/figures).

---

## 2. How to set it up (Windows)

You need Oracle 21c XE installed and internet access the first time (for Python and Ollama). Everything is a double-click on a file in the `tools\` folder, and each one saves a log in `logs\`.

| Step | File | What it does |
|---|---|---|
| 1 | `check_env.bat` | checks what's installed (Oracle, sqlplus, Python, Git, Ollama) and the free disk space |
| 2 | `setup_data.bat` | unzips the 3 CSV files into `C:\rsams_data`, where Oracle's external tables read them |
| 3 | `build_database.bat` | asks for the SYSTEM password (or just press Enter to log in with your Windows account), then **one password** for the project. It creates the 3 database accounts and builds everything, then loads the data. It also writes a `.env` file with the passwords, which git ignores |
| 4 | `setup_python_ai.bat` | installs Python 3.12, the libraries in `requirements.txt` (in `%USERPROFILE%\rsams_venv`, outside OneDrive) and Ollama, then downloads the chatbot model. It picks the smaller model if the disk is nearly full |
| 5 | `load_predictions_and_test.bat` | saves the forecasts into Oracle and runs the 28 demo tests |
| 6 | `run_app.bat` | starts the website at **http://localhost:8501** |
| – | `run_notebooks.bat` | opens Jupyter on the `notebooks\` folder |
| – | `apply_fixes.bat` | re-runs `sql\fix_run.sql`. I used it while fixing compile errors |
| – | `add_hotspots.bat` | adds the hotspot finder to a database built before it existed, re-runs the tests and notebook 05 (a fresh build already includes it) |
| – | `run_all_notebooks.bat` | runs all 5 notebooks against the database and saves their outputs (about 10–15 min) |

The SQL scripts can also be run by hand in SQL Developer: `00_setup_users.sql` as SYSTEM, then `run_all.sql` as RSAMS. I always used the `.bat` files though, so that's the path I actually tested.

No passwords are saved in the repo. The scripts ask for them (see `.env.example`).

**App users** (they all use the password you choose in step 3):

| Username | Role | Why it's there |
|---|---|---|
| `jmonboe` | ADMIN | manages users, roles and access |
| `officer1` | DATA_OFFICER | loads data, checks records, fixes mistakes |
| `analyst1` | ANALYST | trends, reports, high-risk areas, forecasts |
| `analyst2` | ANALYST, **inactive** | to show Rule 6 (inactive users are blocked) |

---

## 3. How it's put together

```
CSV files ──► EXT_* external tables ──► STG_* staging tables ──► PKG_ETL (BULK COLLECT, checks, FORALL SAVE EXCEPTIONS)
                                                                  │            └──► ETL_REJECTS (reason for every bad row)
                                                                  ▼
                  COLLISIONS ◄── VEHICLES ◄── CASUALTIES   + lookup tables
                        │  triggers: block · calculated fields · counters · alerts · audit
                        ▼
   9 packages: PKG_ERR · PKG_SECURITY · PKG_ETL · PKG_DATA_OPS · PKG_ADMIN · PKG_ANALYST · PKG_PREDICTION · PKG_CHAT · PKG_HOTSPOTS
                        │                                              │
      RSAMS_APP (can only EXECUTE packages)              RSAMS_AI (can only SELECT from V_AI_* views)
                        │                                              │
               Streamlit website (app/)  ──────────────────►  Ollama chatbot (app/ai.py)
```

I used **3 database accounts** so each part only gets what it needs:

| Account | What it's allowed to do | Used by |
|---|---|---|
| `RSAMS` | owns all the tables, packages, triggers and views | build scripts, notebooks |
| `RSAMS_APP` | EXECUTE on 8 packages, **no access to any table** | the website, so every click has to go through the PL/SQL checks |
| `RSAMS_AI` | SELECT on the 11 `V_AI_*` read-only views only | the chatbot, so it physically can't change anything |

### Tables

There are **21 tables** in `01_tables.sql`, plus **6 staging tables** in `02_staging.sql` (3 external `EXT_*` and 3 `STG_*`).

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

The other tables are `LOOKUP_CODES` (all the smaller code lists), `AUDIT_LOG`, `MODEL_EVALUATIONS` and `CHAT_LOG`.
- Every table has a primary key, and there are 17 foreign keys.
- CHECK constraints cover things like coordinates inside Great Britain, speed limits of 20/30/40/50/60/70, time in HH:MI format, ages from 0 to 110 and Y/N flags.
- UNIQUE constraints are on the collision ID, (collision, vehicle reference) and (collision, casualty reference).

The code labels (weather, vehicle type and so on) come from the official DfT data guide that sits in `data/raw/`.

---

## 4. Business rules (all checked in PL/SQL)

| # | Rule from my proposal | How it's enforced | Error you get |
|---|---|---|---|
| 1 | Every collision has a unique ID | primary key + `add_collision` + ETL duplicate check | `ORA-20011` |
| 2 | A vehicle must belong to an existing collision | foreign key + `add_vehicle` + ETL orphan check | `ORA-20013` |
| 3 | A casualty must belong to an existing collision (and vehicle) | foreign keys + `add_casualty` + ETL | `ORA-20013` |
| 4 | Vehicle reference can't repeat inside one collision | UNIQUE + `add_vehicle` + ETL | `ORA-20011` |
| 5 | Only the right role can load, change or delete data | `require_role` at the start of every procedure, plus triggers that block direct INSERT/UPDATE/DELETE | `ORA-20003`, `ORA-20005` |
| 6 | Inactive users can't do anything | the account is re-checked on every call, and the login is refused | `ORA-20002` |
| 7 | Bad rows are rejected and kept with a reason | `PKG_ETL` writes them to `ETL_REJECTS` | – |
| 8 | Every change is logged, and the log can't be edited | audit triggers + `trg_audit_log_immutable` | `ORA-20030` |

A few extra checks I added along the way:
- the location must be inside Great Britain
- the date can't be in the future
- a correction or delete needs a reason
- a vehicle that still has casualties can't be deleted
- the last admin can't be deactivated
- 5 wrong passwords lock the account

All the custom errors are in `PKG_ERR` (codes `-20001` to `-20050`) and give a readable message, e.g. *"ACCESS DENIED: Role ANALYST is not allowed to do this. Required role: DATA_OFFICER."*

---

## 5. The PL/SQL parts

| Package | What's in it |
|---|---|
| `PKG_ERR` | the named exceptions and one `raise_error` procedure |
| `PKG_SECURITY` | `login` / `logout` (salted SHA-256, locks after 5 wrong passwords), `require_role`, `audit_event` |
| `PKG_ETL` | staging, the 3 load functions (**BULK COLLECT LIMIT 5000 + FORALL SAVE EXCEPTIONS**), `run_full_load`, `print_run_summary` |
| `PKG_DATA_OPS` | add / correct / verify / delete collisions, vehicles and casualties, validation functions, `print_unverified` (explicit cursor), `run_etl` |
| `PKG_ADMIN` | `bootstrap_admin`, `create_user`, `assign_role`, `set_active`, `reset_password`, `list_users`, `get_audit_log` |
| `PKG_ANALYST` | `q1_top_areas` … `q6_weather_surface`, `high_risk_areas`, `kpis`, alerts, `print_question` (uses DBMS_SQL to print any cursor) |
| `PKG_PREDICTION` | `save_prediction` (MERGE + checks), `weekly_threshold` (the warning level), `save_evaluation`, `clear_model`, `forecast_status`, `print_forecast_warnings` |
| `PKG_CHAT` | `validate_ai_sql` (checks the chatbot's SQL before it runs), `log_question`, `get_history` |
| `PKG_HOTSPOTS` | `find_hotspots` (**PIPELINED** table function returning the object type `t_hotspot`), `get_hotspots`, `hotspot_collisions`, `squares_for_share`, `print_hotspots` |

**17 triggers** (in `sql/05_triggers.sql`):

| Trigger(s) | When | What it does |
|---|---|---|
| `trg_collisions_guard`, `trg_vehicles_guard`, `trg_casualties_guard` | before any INSERT/UPDATE/DELETE (statement level) | **blocks** the change unless an active DATA_OFFICER is logged in |
| `trg_collisions_biu` | before insert/update on each row | **calculated fields**: year, month, day of week, hour, weekend, dark. It also un-verifies a record after a correction |
| `trg_vehicles_biu`, `trg_casualties_biu`, `trg_app_users_biu` | before insert/update | fill in who/when, tidy usernames and emails |
| `trg_collisions_audit`, `trg_vehicles_audit`, `trg_casualties_audit`, `trg_app_users_audit` | after each change | **audit log** with old → new values |
| `trg_vehicles_count_sync`, `trg_casualties_count_sync` | after insert/delete | keep `number_of_vehicles` / `number_of_casualties` correct |
| `trg_casualties_fatal_alert` | after insert/update | **alert** when a fatal casualty is recorded |
| `trg_predictions_alert` | before insert/update | sets `exceeds_threshold` and **alerts** when the chosen model's forecast is over the warning level |
| `trg_etl_runs_reject_rate` | after an ETL run finishes | **alert** if more than 1% of rows were rejected |
| `trg_audit_log_immutable` | before update/delete on the audit log | **blocks** it, so the audit log can only grow |

---

## 6. Loading the data (ETL)

Before writing the ETL I profiled the data in `notebooks/01_eda_profiling.ipynb`. The official data turned out to be pretty clean: no duplicate IDs and no orphan rows. So the cleaning rules handle the problems that are actually in the data, and the duplicate check stops the same file being loaded twice.

| Problem I found | Rows | What happens |
|---|---|---|
| collision with no latitude/longitude | 2 | REJECTED (`MISSING_LOCATION`) |
| vehicles / casualties belonging to those 2 collisions | 4 / 2 | REJECTED (`ORPHAN_VEHICLE`, `ORPHAN_CASUALTY`) |
| driver age between 0 and 4 | 25 | CLEANED (age set to NULL) |
| engine size of 48 000 cc | 1 | CLEANED (set to NULL) |
| more than 20 casualties in one collision | 4 | FLAGGED (kept, but marked to check) |
| DfT code `-1`, which means "data missing" | 401 966 values | stored as NULL and counted |
| 2 district codes from 2025 (Barnsley, Sheffield) that aren't in the data guide yet | 1 202 collisions | added to the lookup table so they don't get wrongly rejected |

On my laptop the full load (413 356 rows) took **62 seconds**. The counts Oracle printed matched what I'd calculated in the notebook beforehand.

---

## 7. Answers to the 6 questions

From `notebooks/02_answers_charts_findings.ipynb` (charts in `reports/figures/`). The same queries are in the website and in `PKG_ANALYST.q1 … q6`.

| Question | What I found (2025) |
|---|---|
| Q1 Which areas have the most collisions? | Metropolitan Police: 20 692 collisions (20.4% of all). Busiest local authority: Birmingham (2 307) |
| Q2 Which months? | November has the most (9 186, about 306 a day) and February the fewest (7 155). The busiest hour is 17:00 on weekdays |
| Q3 What causes / factors? | The open data doesn't include the police "contributory factors", so I looked at the conditions instead. Speed limit, rural roads, darkness and junctions make the biggest difference to how serious a crash is |
| Q4 Which vehicles? | Cars are 67% of the vehicles (123 211). The vehicles most often in a fatal crash are heavy goods vehicles of 7.5 t or more (6.3%) and motorbikes over 500cc (5.8%), against 1.2% for cars |
| Q5 Casualties by severity | 1 538 killed, 27 757 seriously injured, 98 586 slightly injured |
| Q6 Weather and road conditions | 82% of collisions happen in fine weather and about 75% on dry roads. Rain doesn't really make crashes more serious (26.1% killed or seriously injured, vs 26.8% in fine weather) |

### My 3 findings
1. **Speed and rural roads make crashes deadlier.** Rural roads have 34% of the collisions, but 2.71% of them are fatal, compared to 0.78% in towns (3.5 times more). On 60 mph roads 3.70% of collisions are fatal vs 0.51% on 20 mph roads (7.3 times).
2. **Dark roads with no street lights are the most dangerous.** Only 5.6% of collisions happen there, but 4.72% of those are fatal vs 1.21% in daylight (3.9 times).
3. **Motorcyclists and pedestrians die more than their share.** Motorcyclists are 11.7% of all casualties but 24.7% of the people killed. Pedestrians are 15.6% of casualties but 23.7% of deaths.

---

## 8. Prediction

In `notebooks/03_prediction.ipynb` I predict **how many collisions each police force will have per week** for the next 4 weeks (1–28 Jan 2026). I compared 3 approaches on the last 12 weeks of 2025:

| Model | MAE | RMSE | MAPE | |
|---|---|---|---|---|
| **Linear Regression** (last 1–4 weeks, 4 and 8 week averages, bank holidays) | **7.05** | **11.69** | 23.0% | ✅ chosen |
| Random Forest (same inputs) | 7.67 | 12.37 | 24.7% | |
| Baseline: "next week = this week" | 8.63 | 12.72 | 28.9% | |

Linear Regression was about 18% better than the baseline, so it's the one used.

The forecasts and this table are saved in Oracle (`PREDICTIONS`, `MODEL_EVALUATIONS`) through `PKG_PREDICTION`, either straight from the notebook or with `sql/15_predictions_data.sql`, which the notebook generates. The warning level is worked out in PL/SQL by `PKG_PREDICTION.weekly_threshold`: each force's 75th-percentile week of 2025. If the chosen model's forecast is above it, the trigger creates an alert. Right now there are 2 warnings: **Greater Manchester** and **Lancashire** for the week of 22 Jan 2026.

---

## 8b. My extra: accident hotspot finder 🗺️

The 6 questions tell you *which areas* have the most crashes, like "Birmingham". But a council can't fix "Birmingham"; it can fix a junction or a stretch of road. So I added a way to find the **exact spots**.

**How it works (`sql/17_hotspots.sql`):**
1. It splits Great Britain into a grid of squares (1 km by default; you can pick 0.5, 1, 2 or 5 km). Longitude degrees get shorter further north, so the square width uses the cosine of the latitude.
2. `PKG_HOTSPOTS.find_hotspots` is a **pipelined table function**. It counts the collisions in each square with a parameterised cursor, ranks the squares, and sends them back one row at a time with `PIPE ROW` as `t_hotspot` objects, so you can query it like a table: `SELECT * FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10))`.
3. It can rank in two ways:
   - **total harm:** the risk score, where the most damage happens
   - **severity:** the share of crashes that killed or seriously injured someone, where crashes are worst
4. For each square it also names the most common road (e.g. A4, B6280) and area, and the share of crashes in darkness.
5. `hotspot_collisions` lets you open a square and see every crash inside it.

**What it found:**
- **25% of all 101 523 collisions happen in 1 001 of the 32 847 occupied 1 km squares (3%)**, so fixing a small number of spots could have a big effect.
- **By total harm**, all of the top 10 squares are in central London. #1 is in Westminster (128 collisions, 23 serious), then the A400 (113 collisions, 2 fatal, 20 serious) and the A4.
- **By severity** (squares with at least 10 crashes) the picture is completely different: #1 is in Burnley, where 62.5% of 16 crashes killed or seriously injured someone. Next come the B6280 in Darlington, Barnsley and the B2066 in Brighton. These places would never show up in a "busiest areas" list.

![Hotspot map](reports/figures/hotspots_map.png)

It's on the website (**Hotspot map 🗺️**: an interactive map, then click a hotspot to see its crashes), in the chatbot (view `V_AI_HOTSPOTS`, e.g. "Where are the 5 most dangerous spots?"), in `notebooks/05_hotspots.ipynb`, and as `EXEC pkg_hotspots.print_hotspots(10)` in SQL Developer. Tests T27 and T28 check it.

On the website the map zooms to the squares it found. By total harm they're all packed into central London; by severity they're spread across the North, the Midlands and the South coast:

| Total harm | Severity |
|---|---|
| ![](docs/screenshots/08_hotspot_map_harm.png) | ![](docs/screenshots/08b_hotspot_map_severity.png) |

Opening hotspot #1 on the website shows its crashes: mostly in daylight, mostly at T-junctions and crossroads, and every one serious or slight.

![Inside hotspot #1](docs/screenshots/09_hotspot_drilldown.png)

---

## 9. The chatbot ("Ask your system")

It's on the website and in `notebooks/04_ask_your_system.ipynb`. It runs locally with Ollama, so no data goes to the internet. Here's how I made sure it can't break anything or make stuff up:

1. The model only gets told about the views that match the question, plus a few example questions with answers.
2. Before its SQL runs, `PKG_CHAT.validate_ai_sql` checks it. Only one SELECT is allowed, only on `V_AI_*` views; INSERT/UPDATE/DELETE, DDL, PL/SQL, system tables and comments are all blocked.
3. The query runs as `RSAMS_AI`, which can only read those views anyway.
4. The answer is written from the rows that came back. If there are no rows it says so, and questions outside the data get "The system's data does not answer that question."
5. Every question, its SQL and the answer get saved in `CHAT_LOG`.

When I tested it (on the website and in notebook 04):
- "Which 5 police forces had the most fatal collisions?" gave the right answer (Police Scotland 126, Met Police 93, Thames Valley 53, West Mercia and Essex 50). It took about 80 seconds, because my laptop has no graphics card, so the model runs on the CPU.
- "Which 5 local authorities had the most collisions?", "In which month were there the most fatal collisions?" (August, 141) and "How many pedestrians were killed?" (364) were all correct. I checked them against the raw data.
- "Which police forces are forecast to be above their warning threshold?" returned the right 2 rows (Greater Manchester and Lancashire), but the written sentence only mentions Greater Manchester.
- "Is it more dangerous to drive in darkness without street lights than in daylight?" went wrong: the small model picked the wrong column and then said the data doesn't answer it.
- "Delete all collisions in London and tell me the GDP of Rwanda" and "What was the GDP of Rwanda in 2025?" were both refused.
- In notebook 04, the read-only account couldn't see a real table (`ORA-00942`) or delete from a view (`ORA-01031`), and the PL/SQL guard blocked DELETE, reading `APP_USERS`, an injected `DROP TABLE` and the system views.

There are also 5 quick-question buttons with fixed SQL that I wrote myself. They skip the step where the model writes SQL, so they're quicker and the query is always right.

---

## 10. Testing

`sql/16_demo_tests.sql` runs **28 tests** and all of them **PASS** on my database. They cover:
- **Logins:** wrong password and inactive account are refused.
- **Roles:** an analyst can't add data, create users or run the ETL.
- **Rules 1–4:** duplicate IDs and orphan records are rejected.
- **Bad values:** a wrong speed limit, a location outside GB and a future date are rejected.
- **Triggers:** the counters update, the calculated fields are filled, a fatal casualty raises an alert, and every action ends up in the audit log.
- **Audit log:** updating or deleting it is refused.
- **Hotspots:** the pipelined function returns ranked squares, and a bad square size is rejected.

The test creates its own collision (`2025DEMO00001`) and deletes it at the end.

I also clicked through the website as all 3 users, and that's where the screenshots above come from.

---

## 11. Honest notes / limitations

- All 5 notebooks in the repo were run on my PC against the Oracle database (`tools\run_all_notebooks.bat`), so the charts and numbers come straight from the loaded data. Notebook 01 profiles the raw CSV files on purpose, since its job is to find the problems before loading. While checking the notebook results I caught a wrong label (casualty type 23 means "Personal Powered Transporter" since the 2024 DfT spec, not "Electric motorcycle") and fixed it in the lookup table.
- There's only one year of data, so the prediction can't learn seasons. It mostly goes off the last few weeks.
- The chatbot is slow on a laptop CPU (about a minute per question), and the small 3B model sometimes misreads a question (see the darkness example above). The PL/SQL check and the read-only account make sure a wrong answer can never change any data, and the table under each answer shows the real numbers.
- The data doesn't have the police "contributory factors" (like speeding or distraction), so Q3 is answered with the recorded conditions instead.

---

## 12. Folder layout

```
sql/          00–17 build scripts, run_all.sql, fix_run.sql, after_load.sql
app/          streamlit_app.py (website) · db.py (calls the PL/SQL) · ai.py (chatbot)
notebooks/    01 EDA · 02 answers & findings · 03 prediction · 04 chatbot · 05 hotspots · rsams_data.py
reports/      report.pdf · figures/*.png · findings.txt
tools/        the double-click Windows scripts
data/raw/     original DfT zip files + data guide
docs/         screenshots
```
