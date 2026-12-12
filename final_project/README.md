# BikeFlow: Bike Sharing Rental and Demand Prediction System

**Database Development with PL/SQL  Final Project**
**Names:** Kavumbagu Nicolas | **ID:** 28289 | **Group:** E
**Database:** Oracle 21c XE · PL/SQL · SQL Developer · Python (charts and AI) · Ollama (local AI model)

---

## 1. The problem

In a bike sharing system, three things go wrong every day:

1. **Riders get stuck.** Some stations run out of bikes, others are so full that a bike cannot be returned.
2. **Broken bikes stay hidden.** Operators cannot easily see which bikes need repair, so a broken bike can be rented again.
3. **Demand is a guess.** Nobody knows in advance which stations will be busy, so bikes are not moved in time.

## 2. The solution

BikeFlow is an Oracle database where all rules and security are written in PL/SQL:

| Problem | What BikeFlow does |
|---|---|
| Riders get stuck | Tracks the bikes at every station, blocks renting from an empty station or returning to a full one, and creates a **LOW_STOCK** alert automatically |
| Broken bikes stay hidden | Technicians mark bikes as broken, and the system **blocks a broken bike from being rented** |
| Demand is a guess | **Predicts next week's rides per station** (two methods compared) and warns managers with a **HIGH_DEMAND** alert |

## 3. Users and roles

| Role | What they can do | What they cannot do |
|---|---|---|
| **Rider** | Rent and return a bike, see their own trips, see a station | Change stations, see other riders |
| **Technician** | Mark a bike broken or repaired, see the repair history | Rent bikes, change accounts |
| **Manager** | Add, deactivate and activate accounts, change station capacity, see all reports, alerts and the prediction | — |

Permissions are stored in the table `ROLE_PERMISSIONS`. Every action calls `pkg_security.check_access` first.
An **inactive account cannot do anything**.

## 4. Real data

| | |
|---|---|
| Source | Capital Bikeshare system data – https://capitalbikeshare.com/system-data |
| File | `202609-capitalbikeshare-tripdata.csv` (September 2026, 134 MB) |
| Rows | **676,808 trips** |
| Columns | ride ID, bike type, start and end time, start and end station, coordinates, member or casual |
| Second source | Capital Bikeshare live station feed (GBFS `station_information`) – **878 stations with their real capacity** |

The CSV file is not in the repository (it is over GitHub's 100 MB limit). Download it from the link above
and put it in `C:\bikeflow\data`.

## 5. Database design

**14 tables** with primary keys, foreign keys and constraints (NOT NULL, CHECK, UNIQUE):
**14 PK · 17 FK · 6 UNIQUE · 80+ CHECK / NOT NULL**.

![ERD](docs/ERD/Relational_1.png)

| Group | Tables |
|---|---|
| Users and roles | `ROLES`, `ROLE_PERMISSIONS`, `APP_USERS` |
| Stations and bikes | `STATIONS`, `BIKE_TYPES`, `BIKES` |
| Historical layer (real data) | `LOAD_RUNS`, `TRIPS`, `REJECTED_ROWS` |
| Live layer (system use) | `RENTALS`, `REPAIR_LOG`, `STATION_ALERTS`, `PREDICTIONS` |
| History | `AUDIT_LOG` |

**Two layers.** The trip file has no bike ID and no rider ID. So the **real trips** (historical layer) are used for
the questions and the prediction, and the **live layer** (bikes, accounts, rentals) is where the rules and
triggers work. Both layers share the same stations.

Some design choices:
- `station_id` is text because it comes from the data (`'31727'`).
- The station foreign keys in `TRIPS` can be NULL: e-bikes can be parked away from a station.
- `AUDIT_LOG` has no foreign key, so the history stays even if a user or bike is deleted.
- Two unique indexes on `RENTALS` make sure a rider and a bike can only have **one ACTIVE rental**.

## 6. Loading and cleaning the data

```
CSV file → external table (EXT_TRIPS) → staging table (STG_TRIPS, all text)
         → pkg_data_load (BULK COLLECT LIMIT 10000 + FORALL SAVE EXCEPTIONS)
         → TRIPS (good rows)  +  REJECTED_ROWS (bad rows with the reason)  +  LOAD_RUNS (report)
```

Before cleaning, I profiled the raw data with SQL (`03_eda_raw.sql`). Problems found and decisions:

| Problem | Rows | Decision |
|---|---|---|
| Spaces at the end of station names | 30,190 | **Fixed** with TRIM |
| Trips shorter than 1 minute (false start) | 15,419 | **Rejected** |
| No end location (bike not returned) | 404 | **Rejected** |
| Started outside September | 50 | **Rejected** |
| Longer than 24 hours (bike lost) | 12 | **Rejected** |
| E-bike trips without a station | about 105,000 | **Kept** (normal for e-bikes, coordinates are valid) |
| Duplicate IDs, bad timestamps, unknown types | 0 | Checked, nothing found |

A row with several problems is rejected once, with its first reason.

**Result: 676,808 read → 660,923 loaded (97.65%) → 15,885 rejected (2.35%). Check: read = loaded + rejected → PASS.**

![Load report](screenshot/01_load_report.png)

## 7. Business rules (all in PL/SQL)

| Rule | Where it is enforced | Error |
|---|---|---|
| R1 An inactive account cannot do anything | `pkg_security.check_access` | ORA-20202 |
| R2 A broken bike cannot be rented | `pkg_bikeflow.rent_bike` + trigger `trg_bikes_guard` | ORA-20204 |
| R3 One active rental per rider | `pkg_bikeflow.rent_bike` + unique index | ORA-20205 |
| R4 A station cannot go over capacity or rent from empty | `rent_bike`, `return_bike`, `change_capacity` + compound trigger | ORA-20206 / 20207 |
| R5 A ride must end after it starts | `return_bike` + trigger `trg_rentals_before` | ORA-20208 |
| R6 Only a manager can change capacity or accounts | `pkg_security.check_access` with `ROLE_PERMISSIONS` | ORA-20203 |

All error codes and messages are in one package, `pkg_errors`.

![Rule error](screenshot/03_rule_error.png)
![Inactive user](screenshot/04_inactive_user.png)

## 8. Triggers and history

| Trigger | What it does automatically |
|---|---|
| T1 `trg_rentals_before` | Calculates the ride duration, blocks an end time before the start (R5) |
| T2 `trg_rentals_after` | Changes the bike status and the number of bikes at the station |
| T3 `trg_stations_alerts` | Creates a LOW_STOCK or FULL alert when a limit is crossed, closes it when the station recovers |
| T4 `trg_bikes_guard` | Blocks a BROKEN bike from becoming IN_USE (R2) |
| T5 `trg_repair_log_status` | The technician's log sets the bike to BROKEN or AVAILABLE |
| T6 `trg_bikes_station_capacity` | **Compound trigger**: no station can hold more bikes than docks (R4) |
| T7 `trg_predictions_alert` | Creates a HIGH_DEMAND alert from the prediction |
| H1–H4 `trg_audit_*` | Write every change of accounts, stations, bikes and rentals to `AUDIT_LOG` (who, what, when) |

Refused actions are also written to `AUDIT_LOG` as `DENIED` (with an autonomous transaction).

**Mutating table:** T6 needs to count the bikes in `BIKES` while `BIKES` is being changed. A normal row trigger
would give ORA-04091. The compound trigger remembers the stations in the row part and counts them in the
after-statement part, when the table is stable.

The go-live test (`11_go_live_test.sql`) checks every rule and trigger: **21 of 21 PASS**.

![Go-live test](screenshot/02_go_live_test.png)
![Triggers](screenshot/07_triggers.png)

## 9. Answers to my questions

| Question | View |
|---|---|
| Q1 Which stations are the busiest? | `v_q1_busiest_stations` |
| Q2 What are the peak hours? | `v_q2_peak_hours` |
| Q3 Members or casual riders: how do they compare? | `v_q3_member_vs_casual` |
| Q4 Which stations often run low on bikes? | `v_q4_stations_running_low` (net flow = arrivals – departures) |
| Q5 How long are rides for each bike type? | `v_q5_duration_by_bike_type` |

![Q1](docs/charts/q1_busiest_stations.png)
![Q2](docs/charts/q2_peak_hours.png)
![Q3](docs/charts/q3_member_vs_casual.png)
![Q4](docs/charts/q4_stations_running_low.png)
![Q5](docs/charts/q5_duration_by_bike_type.png)
![Daily trips](docs/charts/daily_trips.png)

## 10. My 3 findings

1. **Weekdays are for commuting, weekends for leisure.** On weekdays the busiest hour is 17:00
   (2,487 trips on average) with a second peak at 8:00 (1,941). On weekends the busiest time is midday
   (1,616 at 12:00) and 8:00 has only 606.
2. **Some uptown stations are emptied every day.** 54 stations are HIGH risk (they lose bikes on 20 or more
   of the 30 days). 11th & Kenyon St NW loses 17.5 bikes a day with only 39 docks, so it would be empty in
   about 2 days without moving bikes there.
3. **Casual riders ride longer.** Members make 71.7% of the trips, but casual riders ride 16.7 minutes on
   average against 11.1 for members (about 50% longer). On classic bikes it is 24.0 against 12.2 minutes.

![Stations that run low](screenshot/05_report_q4.png)

## 11. Prediction

**What:** rides started per station per day for the next week (1–7 October).
**Two methods** (in `pkg_prediction`): a 7-day **moving average** and a **linear regression** (`REGR_SLOPE`, `REGR_INTERCEPT`).
**Test:** trained on 1–23 September, predicted 24–30 September, compared with what really happened.

| Method | MAE (rides per station per day) | Week total predicted | Actual |
|---|---|---|---|
| **Moving average** (winner) | **5.82** | 125,144 | 125,310 |
| Linear regression | 5.99 | 123,370 | 125,310 |

The moving average wins. One month is too short for a real trend, so the regression line follows noise.
Neither method knows weekends or weather, so single days can be off (for example 26–27 September).

**Used in the system:** the trigger T7 creates a **HIGH_DEMAND** alert when a station is predicted to have
3 times more rides than docks in one day. **75 stations** got a warning.

![Prediction test](docs/charts/prediction_backtest.png)
![Forecast](screenshot/06_forecast.png)

## 12. Ask your system (AI)

`final_project/python/ask_bikeflow.py` – the user types a question in normal words:

1. A free local model (**Ollama, qwen2.5-coder:3b**) writes one SELECT on my views.
2. Python checks it: only one SELECT, only the allowed views.
3. Oracle runs it as **`bikeflow_ai`**, a user that can only SELECT from 9 views (no tables, no personal data).
4. The model answers **only from the rows returned**. If the data cannot answer, it says so.
   If the user asks to change data, it answers that it is read-only.

So the AI reads only views, never changes data, and does not invent information.
Every question is saved in `final_project/docs/ai_session_log.md`.

![AI assistant](screenshot/08_ai_assistant.png)

## 13. Easy way to use the system (Option B)

`pkg_app` has **one procedure per user action** and prints clear results with DBMS_OUTPUT.
Errors are shown in one line with "Nothing was changed".

```sql
SET SERVEROUTPUT ON
EXEC pkg_app.help('rider_jean');
EXEC pkg_app.rent_bike('rider_jean', '30200');
EXEC pkg_app.return_bike('rider_jean', '31101');
EXEC pkg_app.report_stations_running_low('mgr_nicolas', 10);
EXEC pkg_app.report_forecast('mgr_nicolas', 10);
```

All demo calls are in `15_demo_interface.sql`.

Demo accounts: `mgr_nicolas` (manager), `tech_aline` (technician), `rider_jean`, `rider_grace`, `rider_paul` (riders),
`rider_old` and `tech_eric` (inactive, to test R1).

## 14. How to run it

1. Put `202609-capitalbikeshare-tripdata.csv` in `C:\bikeflow\data`, then run
   `python final_project/python/get_station_capacity.py` (creates `station_capacity.csv`).
2. As **SYSTEM** in XEPDB1: run `00_setup.sql` (users `bikeflow` and `bikeflow_ai`, directory).
3. As **BIKEFLOW**, run the scripts in order:

| Script | Content |
|---|---|
| `01_tables.sql` | 13 tables |
| `02_staging.sql` | external table + staging (676,808 rows) |
| `03_eda_raw.sql` | data profiling (optional) |
| `04_station_capacity.sql` | station capacity from GBFS |
| `05_pkg_data_load.sql` | cleaning package + full load (about 3 minutes) |
| `06_pkg_errors.sql` | error codes |
| `07_seed_live_layer.sql` | permissions (14th table), accounts, 7,086 bikes |
| `08_pkg_security.sql` | security package |
| `09_pkg_bikeflow.sql` | business rules package |
| `10_triggers.sql` | triggers T1–T6 and audit H1–H4 |
| `11_go_live_test.sql` | test of all rules (must all PASS) |
| `12_views.sql` | views Q1–Q5 |
| `13_pkg_prediction.sql` | prediction + trigger T7 |
| `14_pkg_app.sql` | interface (Option B) |
| `15_demo_interface.sql` | demo |
| `16_ai_readonly.sql` | read-only access for the AI |

4. Charts: open `final_project/notebook/bikeflow_analysis.ipynb` and run all cells.
5. AI: start Ollama, then `python final_project/python/ask_bikeflow.py`.

## 15. Project structure

```
final_project/
├── README
├── sql/          00_setup.sql ... 16_ai_readonly.sql
├── screenshot/   01_load_report ... 08_ai_assistant
├── python/       get_station_capacity.py, ask_bikeflow.py
├── notebook/     bikeflow_analysis.ipynb
├── docs/         ERD/, charts/, ai_session_log.md, report (PDF)
└──demo/          28289_nicolas_kavumbagu_final_demo_project
```
