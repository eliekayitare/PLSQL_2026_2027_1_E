# FIA Motorsport Circuit Safety and Vehicle Reliability Auditing System

INSY 8311 PL/SQL Final Project. Student: Buregeya Teta Samuella, AUCA ID 28288, Group E.

Short report (PDF): `docs/28288_Buregeya_Teta_Samuella_Report.pdf`. Website code: `web/`.

Demo video (4 min 58 s): <https://drive.google.com/file/d/1xoGMRHGpBweCQSbU9SGhd1GZXoEw1udf/view?usp=drive_link>. What each part shows, with times: `video/README.md`.

## 1. Problem

The FIA needs to know which circuits are dangerous and which teams build unreliable cars, and it needs to act on it: flag a circuit, issue a technical notice to a team, lock a season so old results cannot be changed, and warn a team before a race. This system stores Formula 1 results from 1950 to 2026 in Oracle, cleans the raw data, applies the business rules inside the database with PL/SQL, answers four analysis questions, predicts mechanical failures for 2023 with two methods, and lets a user ask questions through a read-only AI notebook.

Data source: Kaggle "Formula 1 World Championship" by Samuel_Pbq, license CC BY-NC-SA 4.0. Credit the author when reusing it.

## 2. Database design

18 tables in schema `fia_project` (Oracle XE 21.3, pluggable database XEPDB1), plus 8 staging tables.

![ERD](docs/erd.png)

| Group | Tables |
|---|---|
| Security | roles, role_permissions, app_users |
| Core F1 data | constructors, circuits, seasons, races, drivers, status_codes, race_results, pit_stops |
| Safety operations | incident_reports, safety_alerts, tech_notices |
| Prediction | failure_predictions |
| System logs | audit_log, rejected_rows, load_log |
| Staging (raw text) | stg_circuits, stg_constructors, stg_drivers, stg_seasons, stg_status, stg_races, stg_results, stg_pit_stops |

Definitions used everywhere:
- Starter: a result whose status is not 54 or 136 (did not start).
- Collision: status category COLLISION (status ids 3, 4, 100, 125).
- Mechanical failure: status category ENGINE, GEARBOX, BRAKES or SUSPENSION.
- DNF: a starter whose status category is not FINISHED or LAPPED.

## 3. Data cleaning and loading

1. The CSV files were loaded as raw text into the staging tables with `scripts/load_staging.py` (an external table was tried first and failed with ORA-29913 / KUP-04044, so Python was used instead).
2. `pkg_data_load` cleans staging into the real tables with BULK COLLECT (LIMIT 5000) and FORALL. The Kaggle null marker `\N` becomes NULL. Rows that break a rule are not loaded; they go to `rejected_rows` with the reason, and every file gets one line in `load_log`.

Result of the load (from `load_log`):

| File | Staged | Loaded | Rejected | Flagged |
|---|---|---|---|---|
| circuits.csv | 78 | 78 | 0 | 0 |
| constructors.csv | 205 | 205 | 0 | 0 |
| drivers.csv | 835 | 835 | 0 | 0 |
| seasons.csv | 77 | 77 | 0 | 0 |
| status.csv | 136 | 136 | 0 | 0 |
| races.csv | 1169 | 1169 | 0 | 0 |
| results.csv | 26313 | 26313 | 0 | 3971 |
| pit_stops.csv | 13029 | 13020 | 9 | 0 |

Decisions and what they mean:
- 9 pit stops were rejected by the pit-stop rule and kept in `rejected_rows` with the reason.
- Rows in `race_results` with `team_limit_flag = 'Y'` are historical team entries (1950 to 1985) with more than 2 drivers for one team in one race. They are kept and flagged, not deleted.
- 2 circuits had altitude 0, which was set to NULL (unknown).
- Status categories (collision, engine, ...) come from our own mapping of the 136 status labels.

Screenshots: `screenshots/` holds the load screenshots taken while building (see section 10).

## 4. Roles, access and business rules (PL/SQL)

Roles: TRACK_INSPECTOR, TEAM_SAFETY_OFFICER, FIA_ADMIN. Permissions are rows in `role_permissions`, so a rule change is a data change, not a code change. No passwords are stored. Every action procedure calls `pkg_security.check_access(username, action)` first. It raises ORA-20012 when the role is not allowed, and refuses inactive accounts.

| Action code | Who |
|---|---|
| LOG_INSPECTION, FLAG_CIRCUIT | TRACK_INSPECTOR, FIA_ADMIN |
| REPORT_BREAKDOWN, LOG_PIT_INCIDENT, VIEW_RELIABILITY | TEAM_SAFETY_OFFICER, FIA_ADMIN |
| VIEW_DATA | all three roles |
| APPROVE_CERT, SUSPEND_CERT, UNLOCK_SEASON, MANAGE_USER | FIA_ADMIN only |

A team safety officer can only report and view for their own team (ORA-20033 otherwise).

Packages (all in `sql/`):
- `pkg_data_load`: cleaning and load.
- `pkg_security`: access check and who-did-it identifier.
- `pkg_rules`: add a race result (rule iii: at most 2 drivers per team per race, named constant `c_max_drivers`) and add a pit stop (rule iv: lap must be between 1 and the laps completed).
- `pkg_ops`: approve or suspend a circuit certificate, flag a circuit, log inspections and breakdowns, lock or unlock a season, override a result in a locked season (with a note of at least 10 characters), activate or deactivate an account.
- `pkg_warnings`: prints the HIGH risk warnings from the prediction; a team officer sees only their own team.
- `pkg_ui`: the user interface (section 7).

Custom exceptions: ORA-20001, 20010 to 20012 (security), 20020 to 20022 (rules), 20030 to 20033 (operations, 20032 is also raised by the locked-season trigger).

Automatic actions by triggers (in addition to the history):
1. Rule v: if more than 25 percent of the starters of a race had a collision (named constant `c_max_collision_pct`), the circuit is set to HIGH_RISK and one row is written to `safety_alerts`.
2. Rule vi: if a constructor has 3 or more mechanical failures in its last 5 races (named constants `c_min_failures` and `c_window_races`), one row is written to `tech_notices`.
3. Locked season guard: any insert, update or delete on `race_results` of a locked season is blocked with ORA-20032, unless an FIA admin override is active.
4. A HIGH-severity circuit inspection sets the circuit to HIGH_RISK automatically.

Every rule threshold is a named constant, so a rule can be changed in one line and recompiled (`pkg_ops` has `c_min_reason_len` and `c_min_note_len`). Rules v and vi use compound triggers (ids collected per row, processed after the statement) to avoid the mutating table error ORA-04091.

History of changes: four audit triggers (circuits, seasons, race_results, app_users) write who, when, what and the old and new values to `audit_log`.

## 5. Results: four questions and three findings

Charts are in `docs/charts/` and were made in `notebooks/analysis.ipynb` from the SQL views `v_q1` to `v_q4`.

![Q1](docs/charts/q1_circuit_collisions.png)
![Q2](docs/charts/q2_constructor_failures.png)
![Q3](docs/charts/q3_speed_altitude_dnf.png)
![Q4](docs/charts/q4_era_dnf.png)

Important data limit: from the 2023 season the dataset records almost every retirement as the generic status "Retired", with no cause. Cause-based results (collisions and mechanical failures) therefore use seasons 1950 to 2022 only. The overall DNF rate uses all seasons. Fastest lap speed exists only for 2004 to 2024, so speed is compared with the DNF rate of those years only.

Three findings (the notebook prints the same three, computed from the data):
1. **Retirements fell sharply across eras.** The DNF rate was 49.0% of starters in 1950 to 1980 and 16.7% in 2014 to 2026 (42.3% in 1981 to 2013). Mechanical failures fell from 18.6% to 5.8% and collisions from 8.7% to 6.5%, so in the latest era collisions are more common than mechanical failures, while in the two earlier eras mechanical failures were more common.
2. **Long Beach has the highest collision rate** among circuits with at least 5 races: 21.6% of starters over 8 races (seasons up to 2022). Then Zolder 15.7%, Detroit 15.4%, Monaco 13.7% and Indianapolis 12.3%. Long Beach and Detroit have few races, so Monaco (68 races) is the stronger evidence.
3. **Osella is the least reliable team by failure rate (30.5 failures per 100 entries), but Ferrari has the most failures by raw count.** The counts favour teams that raced the longest, so the rate is the fairer measure.

Additional observation: altitude and speed do not explain DNFs. The correlation of altitude with DNF rate is 0.165 over 46 circuits, and speed with DNF rate is -0.263 over 36 circuits (2004 to 2024). Both are weak, and era effects are mixed into the altitude result, so it should not be read as a cause. One altitude value (Autodromo Internacional Nelson Piquet, 1126 m) could not be verified.

## 6. Prediction: two methods, used to warn

`notebooks/prediction.ipynb` predicts the probability that a constructor has a mechanical failure at each 2023 round, with two methods, trained on seasons 1952 to 2017 and tested on 2018 to 2022:

| Method | Brier score (lower is better) | ROC AUC |
|---|---|---|
| MOVING_AVERAGE (constructor's rate over the previous 3 seasons) | 0.0433 | 0.5864 |
| LOGISTIC_REGRESSION | 0.0432 | 0.5747 |

Honest reading: the two methods are essentially tied, and a constant forecast of the 2018 to 2022 average (4.47%) scores 0.0427, so both have little skill beyond the base rate and both over-predict. The predictions are a screening signal, not a certainty.

The final model is refit on 1950 to 2022 and writes 440 rows (2 methods x 220 constructor-round entries) into `failure_predictions`. Risk levels: HIGH at 1.5 times the 2022 average of 4.10% or more, MEDIUM at 0.75 times or more, LOW below. `pkg_warnings.show_risk_warnings` prints the logistic HIGH rows (9 rows, all AlphaTauri).

## 7. Interface

Two ways to use the same PL/SQL packages: the `pkg_ui` package in SQL Developer (Option B), and a small website in `web/` (Option A).

### 7a. Website (Flask, `web/`)

- **Overview** tab: collision ranking, mechanical failures, DNF by era, HIGH warnings and the load report, read from the `v_ai_*` views with the read-only `ai_reader` user.
- **Actions** tab: every action calls `pkg_ui.<procedure>`; the database checks role, account and rules, and its own message is shown ([OK] or [ERROR] with the ORA code).
- **Charts** tab: the analysis charts.
- A floating assistant panel (same logic as the Ask your system notebook).
- Run: `cd web`, `pip install -r requirements.txt`, `python app.py` (it asks for the `ai_reader` and `fia_project` passwords; they are not stored), then open http://127.0.0.1:5000.

### 7b. pkg_ui in SQL Developer

`pkg_ui` has one procedure per user action. Each takes the username first, checks permission, saves with COMMIT on success and prints `[OK]` or `[ERROR]` with the reason. Reports print with DBMS_OUTPUT. `pkg_ui.show_menu` lists every action and who may use it.

```
BEGIN pkg_ui.show_circuit_risk('insp_anna', 5); END;
BEGIN pkg_ui.suspend_circuit('fia_director', 1, 'Barrier repairs needed'); END;
BEGIN pkg_ui.show_warnings('team_ferrari', 2023); END;
```

## 8. Ask your system (read-only AI)

The same assistant is also the floating panel of the website (`web/ask_engine.py`).

`notebooks/ask_system.ipynb` connects as the database user `ai_reader`, which has SELECT on 8 views (`v_ai_*`) and nothing else. It cannot change data because the database refuses, and the last notebook cell proves it (ORA-00942 and ORA-01031). Every answer is one fixed SELECT on one view and the notebook prints the rows, the source view and a caveat. Questions that ask for a change are refused, and questions it cannot answer get "I cannot answer that" with the list of topics. A local model (Ollama) is optional and off by default; if used, its text is discarded when it contains a number that is not in the returned rows.

## 9. How to run

1. Run `sql/` files in numeric order as `fia_project` (the user is created in `01_create_schema.sql` by a DBA). Create the `ai_reader` user (as a DBA, with your own password) before `25_ai_views.sql`.
2. Load staging with `python scripts/load_staging.py` (the CSV files are not in the repository; download them from Kaggle).
3. Run `pkg_data_load`, then `07_security_seed.sql` onward.
4. Notebooks (Python 3.14, oracledb, pandas, matplotlib, scikit-learn, JupyterLab) ask for the database password when they run.
5. Website: see section 7a.
6. Tests: `10b_test_rules.sql` (rules iii and iv and access), `12_test_triggers_v_vi.sql` (rules v and vi, rolled back), `26_demo_checks.sql` (constraint counts, a safe pit-stop reload that is rolled back, trigger list).

## 10. Screenshots

Screenshots are in `screenshots/`, numbered in the order the system was built.

| Step | Files |
|---|---|
| Dataset and license | `01_dataset_row_counts.png`, `02_dataset_license.png`, `03_data_check_summary.png` |
| Schema and tables | `04_schema_created.png`, `05_fia_login_check.png`, `06_tables_part1.png`, `07_tables_part2.png` |
| Staging and profiling | `08_staging_counts.png`, `09_data_profile_a.png`, `09_data_profile_b.png` |
| Load report and rejected rows | `10_load_report.png`, `10b_rejects_and_checks.png` |
| Security | `11_security_setup.png`, `12_access_tests.png` |
| Rules, triggers, history, operations | `14_rules_tests.png`, `15_triggers_created.png`, `16_triggers_test.png`, `17_audit_created.png`, `18_audit_test.png`, `19_ops_created.png`, `20_ops_test.png` |
| Views and charts | `21_views_created.png`, `22_views_results.png`, `22b_views_fixed.png`, `23_chart_q1.png` to `28_chart_q2_teams.png` |
| Prediction and warnings | `29_prediction_views.png` to `32_predictions_stored.png`, `34_warnings_created.png` to `36_warnings_test_part2.png` |
| Interface | `37_ui_created.png`, `38a_ui_menu.png`, `38b_ui_circuit_risk.png`, `38c_ui_constructor_reliability.png`, `38d_ui_errors.png`, `38_ui_history_and_load.png` |
| Website | `44_web_overview.png`, `45_web_actions.png`, `45b_web_actions_report.png`, `46_web_ai_panel.png` |
| Live rule change | `48_live_change_3_drivers.png` |
| Ask your system | `40a_ai_views_created.png`, `40b_ai_views_valid.png`, `40c_ai_grants.png`, `41a_ai_collisions.png`, `41b_ai_reliability.png`, `41c_ai_warnings_era.png`, `42_ai_refusals.png`, `43_ai_readonly_proof.png` |

## 11. Known limits

- Cause-based analysis and the prediction stop at 2022 because the dataset has no failure cause after that.
- The prediction has little skill beyond the base rate.
- Rule vi can issue many notices when re-evaluated over a whole decade (545 in a test); one notice per streak could be a later refinement.
- One altitude value is unverified (see the additional observation in section 5).

## 12. Demo video

The recorded demo is on Google Drive, and the same file (52 MB) is in this repository at `video/28288_Buregeya_Teta_Samuella_Demo.mp4`.

<https://drive.google.com/file/d/1xoGMRHGpBweCQSbU9SGhd1GZXoEw1udf/view?usp=drive_link>

It lasts 4 minutes 58 seconds and has 10 parts: introduction, database design, loading the data, business rules, triggers, the website, access control, change history, charts and findings, and Ask your system. The time of each part and what is on screen are in `video/README.md`.
