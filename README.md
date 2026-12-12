# Wildlife Strike Risk & Incident Management System

**Student:** Yousif AbuAlgasim Ibrahim Bilal (ID 27260), Group E
**Course:** INSY 8311 Database Development with PL/SQL, lecturer Elie Kayitare
**Database:** Oracle Database 21c Express Edition (pluggable database XEPDB1), SQL Developer 24.3.1
**Data:** FAA National Wildlife Strike Database, 362,423 reports (1990 to 2026)

## 1. The problem

Birds and other animals hit aircraft thousands of times a year. Airports need to know
where, when and which animals cause damage, so wildlife officers can act before a flight.
This system loads the FAA strike reports into Oracle, cleans them, lets four kinds of users
work on strikes under strict business rules, answers five questions with charts, predicts
the coming months, and lets a user ask questions in plain English.

## 2. Users and what they can do

| Role | Can do |
|---|---|
| Reporter | Submit a strike, view own strikes |
| Wildlife Officer | Review strikes at their own airport, record actions, view airport risk |
| Safety Analyst | Close damaging strikes, run reports and the prediction, view airport risk |
| Admin | Manage users (add, activate, deactivate), manage reference data, run the load |

What each role may do is stored in the table `ROLE_PERMISSIONS`, not hard-coded.

## 3. Business rules

| Rule | Where it is enforced |
|---|---|
| R1 Only active users with the right role can act | `pkg_security.check_access` (errors -20001, -20002, -20003) |
| R2 Airport, aircraft and species must exist; date not in the future | `pkg_strike.submit_strike` (-20011 to -20014) and the loader (`UNKNOWN_AIRPORT`) |
| R3 Height 0 to 30,000 ft, speed 0 to 500 kts | `pkg_strike` (-20015, -20016) and the loader (`BAD_HEIGHT`, `BAD_SPEED`); limits in `pkg_rules` |
| R4 A damaging strike must be reviewed before it is closed | trigger `trg_strike_status` + `pkg_strike.close_strike` (-20022) |
| R5 Strikes are never deleted, every change is logged | trigger `trg_block_strike_delete` (-20030) + 3 audit triggers into `AUDIT_LOG` |
| R6 An airport above 2,000 strikes is flagged HIGH_RISK | trigger `trg_airport_risk_flag` + an alert in `RISK_ALERTS` |

All limits are constants in `pkg_rules`, so they can be changed in one place and recompiled.

## 4. Database design

17 tables plus 4 loader tables.

- **People and access:** ROLES, APP_USERS, ROLE_PERMISSIONS
- **Reference data (built from the FAA file):** AIRPORTS, OPERATORS, AIRCRAFT_TYPES, SPECIES, FLIGHT_PHASES, DAMAGE_LEVELS, AIRCRAFT_PARTS
- **Strikes and work on them:** STRIKES (the centre), STRIKE_PARTS (one row per part hit), OFFICER_ACTIONS, RISK_ALERTS, STRIKE_PREDICTIONS, AUDIT_LOG, SPECIES_WATCHLIST
- **Loader:** EXT_STRIKES (external table over the CSV), STG_STRIKES, LOAD_RUNS, LOAD_REJECTS

Main design choices:
- Each fact is stored once. An airport name lives only in AIRPORTS, and foreign keys stop a strike from pointing to an airport that does not exist.
- `strike_id` is the FAA record number (INDEX_NR), so every strike can be traced back to the file. New strikes get numbers from `strikes_seq`, which starts at 2,000,000.
- STRIKE_PARTS replaces 34 yes/no columns with one row per part that was hit.
- AUDIT_LOG has no foreign keys, so a history row survives any later change.

## 5. Files and run order

Run the SQL files in this order in SQL Developer (F5). Files 02 and 12 have a short PART A that runs as SYSTEM.

| File | What it does |
|---|---|
| `sql/01_tables.sql` | Creates the tables with named constraints (pk_, fk_, ck_, nn_, uq_) |
| `sql/02_external_table.sql` | Directory `wildlife_dir` and the external table `EXT_STRIKES` over `wildlife_strikes.csv` |
| `sql/03_staging.sql` | Staging table, `LOAD_RUNS`, `LOAD_REJECTS` |
| `sql/04_seed_reference.sql` | Roles, damage levels, aircraft parts |
| `sql/05_pkg_rules.sql` | `pkg_rules` (limits) and `pkg_ctl` (bulk-load switch) |
| `sql/06_pkg_load.sql` | `pkg_load`: cleaning and loading with BULK COLLECT + FORALL |
| `sql/07_security.sql` | `ROLE_PERMISSIONS`, test users, `pkg_security` |
| `sql/08_pkg_strike.sql` | `pkg_strike`: submit, view, review, close |
| `sql/09_triggers.sql` | 7 triggers: 4 automatic actions + 3 audit triggers |
| `sql/10_views.sql` | `v_strike_facts` and one view per question (`v_q1` to `v_q5`) |
| `sql/11_pkg_predict.sql` | `pkg_predict`: two prediction methods, compared, then a forecast |
| `sql/12_ai_views.sql`, `12b_ai_views_fix.sql` | Read-only user `AI_READER` and 6 small `v_ai_` views |
| `sql/13_pkg_app.sql` | `pkg_app`: the user interface |
| `sql/14_creative.sql`, `14b_alert_type_fix.sql` | Species watchlist + pre-flight risk briefing |
| `sql/15_demo_script.sql` | The demo, step by step (run one statement at a time) |
| `notebook/analysis.ipynb` | Charts and findings |
| `notebook/ask_your_system.ipynb` | "Ask your system" (AI) |

**The data file is not in this branch** (98 MB is too big for GitHub). Download the FAA National Wildlife Strike
Database from https://wildlife.faa.gov, export it to `wildlife_strikes.csv` and put it in `C:\wildlife_data`
(the folder that `wildlife_dir` points to) before running file 06.

**Proposal:** [proposal/27260_yousif_abualgasim_proposal.pdf](proposal/27260_yousif_abualgasim_proposal.pdf)  
**Report:** [report/27260_yousif_abualgasim_report.pdf](report/27260_yousif_abualgasim_report.pdf)  
**Presentation:** [presentation/27260_yousif_abualgasim_demo.pptx](presentation/27260_yousif_abualgasim_demo.pptx)  
**Demo video (5 minutes):** PASTE_VIDEO_LINK_HERE

## 6. Loading and cleaning the data

The FAA file is read through an external table into a staging table where every column is text,
so no row fails on the way in. `pkg_load.run_load` then checks every row in PL/SQL, in batches
of 1,000 (BULK COLLECT ... LIMIT 1000), and writes good and bad rows with FORALL.
Every rejected row is kept in `LOAD_REJECTS` with a reason code.

| | Rows |
|---|---|
| Read | 362,423 |
| Loaded | 313,068 |
| Rejected | 49,355 |
| of which UNKNOWN_AIRPORT (FAA code ZZZZ) | 49,346 |
| of which DUPLICATE_ID | 8 |
| of which BAD_HEIGHT (above 30,000 ft) | 1 |

The load takes about 100 seconds. Other problems handled: blank times and phases, damage
codes like `M?`, number-struck ranges like "2-10" split into min and max, padded codes.

![Load report](screenshots/05_load_report.png)

## 7. Business rules in action

A wrong height and a future date are refused with clear messages:

![Rule errors](screenshots/06_rule_errors.png)

An inactive user and a user with the wrong role are refused:

![Access denied](screenshots/07_access_denied.png)

Triggers set the status, update airport totals, flag a high-risk airport, block deletes and fill the audit log:

![Triggers](screenshots/08_triggers.png)

## 8. Findings

The charts are made by `notebook/analysis.ipynb` from the `v_q` views.

**Finding 1: summer has the most strikes, but winter and spring strikes do more damage.**
August has about 4.7 times as many strikes as February, but only 3.7% of them are damaging, compared with about 10% in winter.

![Strikes by month](notebook/charts/q2_months.png)

**Finding 2: the climb is the most dangerous phase.**
Most strikes happen on approach, but 14.2% of strikes during the climb are damaging, compared with 8.3% on approach.

![Flight phase](notebook/charts/q4_phase.png)

**Finding 3: size matters most.**
82% of white-tailed deer strikes and 45% of Canada goose strikes cause damage, compared with about 2% for small birds.

![Species](notebook/charts/q3_species.png)

Sacramento (KSMF) has the most damaging strikes (495), almost twice as many as Denver (255), even though Denver has more strikes overall.

![Airports](notebook/charts/q1_airports.png)

## 9. Prediction

`pkg_predict` predicts the number of strikes per month with two methods and tests both on the last 12 complete months (Sep 2025 to Aug 2026):

| Method | How | Average error (MAE) |
|---|---|---|
| Seasonal moving average | Average of the same month in the 3 previous years | 232.2 |
| Regression | Trend line through the same month over 10 years (`REGR_SLOPE`, `REGR_INTERCEPT`) | **181.1** |

Regression wins, so it is used for the forecast. Months above 2,000 strikes create a `FORECAST_HIGH` alert.

| Month | Expected strikes |
|---|---|
| Sep 2026 | 2,510 (alert) |
| Oct 2026 | 2,087 (alert) |
| Nov 2026 | 1,178 |
| Dec 2026 | 697 |
| Jan 2027 | 587 |
| Feb 2027 | 558 |

![Monthly strikes](notebook/charts/q5_monthly.png)

## 10. Ask your system (AI)

`notebook/ask_your_system.ipynb` answers questions in plain English with a local model (Ollama, `qwen2.5-coder:3b`).
Safety:
- It logs in as `AI_READER`, a database user that can only SELECT from 6 summary views (`v_ai_...`). It cannot see users, raw strikes or change anything.
- Off-topic questions are refused before they reach the model.
- A Python check refuses any SQL that is not a single SELECT on a `v_ai_` view.
- The views leave out tiny groups and "Unknown" values, so the AI cannot give a misleading answer.

![Ask: airports and species](screenshots/12_ask_airport_species.png)
![Ask: forecast and phase](screenshots/12_ask_forecast_phase.png)
![Ask: off-topic refused](screenshots/12_ask_off_topic.png)

## 11. User interface

`pkg_app` is a text interface inside SQL Developer. A user logs in once and sees a menu of only
the actions their role allows (read from `ROLE_PERMISSIONS`). Every command calls the packages above,
so all rules still apply. A refused action shows `*** NOT DONE: reason`.

```sql
SET SERVEROUTPUT ON
EXEC pkg_app.login('reporter_ali');
EXEC pkg_app.report_strike(SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 800, 150, 'S');
EXEC pkg_app.login('officer_grace');
EXEC pkg_app.my_queue;
EXEC pkg_app.review(2000003, 'Goose remains removed, runway checked.');
EXEC pkg_app.login('analyst_sam');
EXEC pkg_app.close_strike(2000003);
EXEC pkg_app.forecast;
```

![Admin menu](screenshots/13_app_admin.png)

## 12. Creative extras

**Species watchlist.** The admin keeps a list of dangerous species (`SPECIES_WATCHLIST`). When anyone reports a watched species, trigger `trg_watchlist_alert` creates an alert straight away.

**Pre-flight risk briefing.** `pkg_briefing.preflight` gives an officer or analyst a risk score out of 100 for one airport on one date, made of four parts: a busy month, a damage rate above the national rate, the share of large animals, and the airport's HIGH_RISK flag. A HIGH briefing is saved as an alert.

![Pre-flight briefing for Sacramento](screenshots/14_briefing.png)

Denver in September scores 60 (MEDIUM): busy, but a low damage rate.

## 13. PL/SQL features used

Packages (9), procedures and functions, cursors and cursor FOR loops, BULK COLLECT with LIMIT and FORALL,
associative arrays, `%TYPE` and `%ROWTYPE`, named exceptions with `PRAGMA EXCEPTION_INIT`,
`RAISE_APPLICATION_ERROR` with numbered errors, 8 triggers (row-level BEFORE and AFTER),
sequences, views, an external table, analytic and regression functions (`STATS_MODE`, `REGR_SLOPE`, `REGR_INTERCEPT`).
