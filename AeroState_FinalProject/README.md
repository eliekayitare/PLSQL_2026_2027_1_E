# AeroState: flight-delay risk system (Oracle PL/SQL)

**Names:** ONDO ABESSOLO Diamant Anthony
**Course:** INSY 8311 Database Development with PL/SQL
**ID:** 26237
**Option:** B (PL/SQL package, one procedure per user action, output with DBMS_OUTPUT)
**Database:** Oracle 21c XE, pluggable database `XEPDB1`, schema `AEROSTATE`

## 1. What the project does

AeroState loads the real US Bureau of Transportation Statistics on-time data for **January 2025** (539,747 flights) and helps an airline operations team to:

1. load and clean the data (external table, staging, clean tables, bad rows kept with a reason);
2. score the delay risk of every route for every day and **raise an alert automatically** when a route-day has at least 20 flights and more than 40% of them delayed;
3. let only an active **Operations Controller** close an alert, and only with a written note;
4. keep a history (who, what, when) of every important change;
5. **forecast** the network delay rate with two methods, compare them and use the better one;
6. answer questions in plain English through "Ask your system", an AI that can read only views.

"Delayed" means an arrival delay of 15 minutes or more. Delays above 600 minutes are flagged as outliers and left out of the averages.

## 2. Folder map

| Folder | Content |
|---|---|
| `sql/01_schema` | user setup, 16 tables, audit column fix, read-only AI user |
| `sql/02_load` | external table, staging, profiling, load run, bad-row test, daily statistics backfill |
| `sql/03_rules` | rule constants package, 7 triggers, rule and audit tests |
| `sql/04_packages` | security, loader, audit, API and forecast packages |
| `sql/05_queries` | the 6 analysis views, demo evidence queries, live demo script |
| `notebook` | `aerostate_findings.ipynb` with the charts (`charts/`) and 5 findings |
| `ask` | `ask_aerostate.py`, the terminal "Ask your system" |
| `docs` | ER diagram, screenshots, proposal and report |

## 3. How to run it

1. Put `flight_delays_2025_01.csv` in `C:\aerostate_data`.
2. In `00_setup_user.sql` replace `"<your_password>"` with your own password (the committed file never holds a real one). Run it as `SYSTEM`. Do the same in `25_ai_user.sql`.
3. Connect as `AEROSTATE` and run the files in this order, with `SET SERVEROUTPUT ON`:

| Step | Files | Purpose |
|---|---|---|
| Tables | `01`, `04` | 16 tables, keys, constraints, 4 seed users |
| Loading | `02`, `03` | external table, staging, profiling |
| Rules and security | `05`, `10`, `06`, `07` | security check, rule constants, flight trigger, loader |
| Load | `08` | run the load and print the load report |
| Test (optional) | `09` | 12 deliberately bad rows, each rejected with a reason |
| History | `11`, `12`, `13` | audit column fix, audit package, test |
| Alert logic | `14`, `15`, `16`, `17`, `18` | alert raising, close rule, daily statistics, tests |
| History triggers | `19`, `20` | audit triggers and test |
| Views and forecast | `22`, `23` | 6 analysis views, forecast package |
| API | `21` | the user actions (needs 22 and 23) |
| AI user | `25` | run as `SYSTEM`, after the views exist |
| Evidence and demo | `26`, `27` | read-only evidence queries, live demo |

4. Notebook: `cd notebook`, `jupyter notebook`, open `aerostate_findings.ipynb`, run the connect cell first (it asks for the password).
5. Ask your system: `python ask\ask_aerostate.py` (needs the `oracledb` package and the `claude` command line tool, logged in).

## 4. Data model

16 tables, 16 primary keys, 16 foreign keys, 5 unique and 16 check constraints.

![ER diagram](docs/aerostate_er_diagram.png)

| Group | Tables |
|---|---|
| Reference | ROLES, USERS, CARRIERS, AIRPORTS, ROUTES, CANCEL_CODES |
| Flights and loading | FLIGHTS, FLIGHT_DELAY_CAUSES, LOAD_REPORT, REJECTED_ROWS |
| Risk and alerts | RISK_THRESHOLDS, ROUTE_DAILY_STATS, ALERTS, PASSENGER_NOTIFICATIONS |
| Forecast | DELAY_FORECAST |
| History | AUDIT_LOG |

![Tables and row counts](docs/screenshots/01_tables_constraints.png)
![Keys and constraints per table](docs/screenshots/01b_tables_constraints.png)

## 5. Data loading and cleaning

The CSV is read by an external table, copied to `STG_FLIGHTS`, then moved by `AEROSTATE_LOADER` into the clean tables. Every row that fails a check is stored in `REJECTED_ROWS` with a reason code and the raw line, and every load is summarised in `LOAD_REPORT`.

* Real file: 539,747 read, 539,747 loaded, 0 rejected.
* Bad-row test: 12 rows rejected under 11 reasons (BAD_CANCEL_CODE, BAD_CAUSE, BAD_DATE, BAD_DELAY, BAD_FLAG, BAD_FLIGHT_NUMBER, BAD_TIME, DUPLICATE_FLIGHT, SAME_ORIGIN_DEST, UNKNOWN_CARRIER, UNKNOWN_ROUTE).

![Load report and rejects by reason](docs/screenshots/02_load_report.png)

## 6. Business rules, roles and errors

| Rule | Where it is enforced | Error |
|---|---|---|
| Inactive account cannot act | `AEROSTATE_SECURITY.check_access` in every API action | ORA-20001 |
| Wrong role cannot act | same check | ORA-20002 |
| Unknown user | same check | ORA-20003 |
| Closing an alert needs a written note | trigger `TRG_ALERTS_CLOSE_RULE` | ORA-20010 |
| Only a CONTROLLER may close an alert (even by plain SQL) | same trigger | ORA-20011 |
| Alert must exist and be OPEN | `AEROSTATE_API.close_alert` | ORA-20020 |
| Invalid input (unknown route, role, user) | API validation | ORA-20021 |
| Forecast needs a back-test, valid horizon | `AEROSTATE_FORECAST` | ORA-20030, ORA-20031 |

| Role | Allowed actions |
|---|---|
| ADMIN | load data, create users, activate/deactivate users, run forecast |
| CONTROLLER | set alert limits, close alerts, run forecast |
| AGENT, CONTROLLER, ADMIN | view open alerts and the forecast |

Rule limits (delay minutes, outlier minutes, default 40% and 20 flights) are constants in `AEROSTATE_RULES`; editing one and recompiling that package changes the behaviour at once (demonstrated in `27_demo_live.sql`).

![Access refusals and broken rules, part 1](docs/screenshots/03a_rules_errors.png)
![Access refusals and broken rules, part 2](docs/screenshots/03b_rules_errors.png)
![Access refusals and broken rules, part 3](docs/screenshots/03c_rules_errors.png)
![Access refusals and broken rules, part 4](docs/screenshots/03d_rules_errors.png)

## 7. Triggers, API and history

Seven triggers (all ENABLED and VALID): `TRG_FLIGHTS_DERIVE`, `TRG_FLIGHTS_DAILY_STATS`, `TRG_STATS_RAISE_ALERT`, `TRG_ALERTS_CLOSE_RULE`, `TRG_THRESHOLDS_AUDIT`, `TRG_ALERTS_AUDIT`, `TRG_USERS_AUDIT`.

Six packages: `AEROSTATE_RULES`, `_SECURITY`, `_LOADER`, `_AUDIT`, `_API`, `_FORECAST`. They use procedures, functions, cursors, custom exceptions and BULK COLLECT with FORALL.

`AEROSTATE_API` actions: `load_flights`, `set_threshold`, `close_alert`, `create_user`, `set_user_status`, `show_open_alerts`, `count_open_alerts`, `run_forecast`, `show_forecast`.

`AUDIT_LOG` records who (application user and database user), what (table, action, record key, old and new value) and when.

![Triggers](docs/screenshots/04a_triggers_objects.png)
![PL/SQL objects, all VALID](docs/screenshots/04b_triggers_objects.png)
![History rows in AUDIT_LOG](docs/screenshots/05_audit_history.png)

## 8. Findings (notebook)

| # | Finding |
|---|---|
| 1 | All 10 worst routes (100+ flights) are flown by regional carriers (OO, MQ, OH, YX); the worst is LNK to DEN, 39.3 minutes average arrival delay |
| 2 | Carrier delay and late aircraft cause 70.88% of delay minutes; weather only 9.07% |
| 3 | Hawaiian is the most punctual (86.45% on time), Frontier the least (74.02%), a gap of 12.4 points; PSA cancels the most (9.0%) |
| 4 | Delays are highest at 19:00 (12.1 min) and lowest at 06:00 (3.2 min); Monday is the worst weekday |
| 5 | Forecast comparison, see section 9 |

![Q1 worst routes](notebook/charts/q1_worst_routes.png)
![Q2 hour and weekday](notebook/charts/q2_delay_by_hour_weekday.png)
![Q3 causes](notebook/charts/q3_delay_causes.png)
![Q4 carriers](notebook/charts/q4_carrier_ontime.png)

## 9. Prediction

Target: the network daily delay rate. Method 1 `MOVING_AVG` (mean of the previous 7 days). Method 2 `DAY_OF_WEEK` (mean of the same weekday earlier). Both are back-tested on 17 days (from 15 January) and compared by mean absolute error (MAE).

| Method | MAE (points of delay rate) | Worst day error |
|---|---|---|
| MOVING_AVG | 6.05 | 17.63 |
| DAY_OF_WEEK | 7.86 | 16.74 |

`MOVING_AVG` wins by 1.81 points. `AEROSTATE_API.run_forecast` uses the best method to store the next 7 days (1 to 7 February 2025: 11.41%) in `DELAY_FORECAST`, and `show_forecast` prints them.

![Forecast comparison](notebook/charts/q5_forecast.png)

## 10. Ask your system

`ask/ask_aerostate.py` connects as `AEROSTATE_AI`, a user that has only `SELECT` on 8 views and `CREATE SESSION`. The script reads the view rows and sends them with the question to the AI, whose rules say to answer only from those tables and otherwise reply exactly: *I cannot answer that from the AeroState views.* No API key is stored in any file.

![Ask your system: an answer and a refusal](docs/screenshots/06_ask_system.png)

## 11. Limits

* One month of data (January 2025); the forecast has only 17 back-test days.
* `RISK_THRESHOLDS.window_size` is used as "minimum flights per day".
* The AI sees view rows only, so it cannot answer questions outside the 8 views (for example passenger counts).
