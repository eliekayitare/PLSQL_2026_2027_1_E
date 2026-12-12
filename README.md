# Global Earthquake Monitoring and Risk Analytics System

INSY 8311 Database Development with PL/SQL - Final Project
Student: STUDENT_ID FIRSTNAME LASTNAME

## The problem
Earthquakes cannot be prevented, and individual earthquakes cannot be predicted reliably.
What can be done is preparation: knowing which regions are hit most often by damaging
earthquakes, how that activity is changing, and which preparedness actions are still unfinished.
This system turns the public USGS earthquake catalog into preparedness priorities for
disaster-management teams. It estimates rates for planning rather than predicting the time,
place, or magnitude of individual earthquakes.

## Users and roles
| Role | What it can do |
|---|---|
| ADMIN | Manage users (activate/deactivate), set alert thresholds, run data loads, correct reviewed events |
| ANALYST | Record and review events, acknowledge/close alerts, compute region risk, run the forecast |
| OFFICER | Watch regions, see alerts, start and complete preparedness plans |

Every action checks the user's role and active status in PL/SQL (`pkg_security.begin_action`),
whether it is called from SQL Developer or anywhere else.

## Data
* Source: USGS Earthquake Catalog API - https://earthquake.usgs.gov/fdsnws/event/1/
* Content: time, latitude, longitude, depth, magnitude, magnitude type, place, event type, status, network (22 columns)
* Filter: magnitude 2.5 and above, 2021 to 2026, downloaded month by month (the API returns at most 20,000 rows per request)
* Size: 165,506 rows read, 164,111 loaded, 1,395 rejected with a reason

## How the data flows
```
SOURCE        RAW                  CLEAN                 EXPLORE / PREDICT        VISUALIZE / ASK
USGS API  ->  stg_eq_ext       ->  earthquakes       ->  v_q1 ... v_q5        ->  notebook charts
(download.py) (external table)     + lookup tables       pkg_forecast             AI on v_ai_* views
              eq_raw (as text)     eq_rejects (reasons)  region_risk, plans       (read-only user)
```

## How to run (in order)
| Step | File | Run as |
|---|---|---|
| 1 | `download.py`, `merge.py` | terminal: `python download.py` then `python merge.py` |
| 2 | `00_setup_as_system.sql` | SYSTEM on XEPDB1 |
| 3 | `01_tables.sql` ... `04_pkg_etl.sql` | EQ_APP |
| 4 | `06_run_load.sql` (with `05_profile_raw.sql` between extract and transform) | EQ_APP |
| 5 | `08_rules_security.sql`, `09_role_packages.sql`, `10_views_forecast.sql` | EQ_APP |
| 6 | `EXEC pkg_analyst.compute_risk(2); EXEC pkg_forecast.run_forecast(2);` | EQ_APP |
| 7 | `analysis.ipynb` (Jupyter) | Python + Ollama (`llama3`) |
| 8 | `11_big_data.sql` | EQ_APP |
| 9 | `app.py` (website) | terminal: `streamlit run app.py --theme.base light` |

`07_reset_load.sql` clears the clean rows of a load so it can be transformed again.

## Database design
21 tables with primary keys, foreign keys and check constraints, including:
`earthquakes` (partitioned by year), `regions`, `region_aliases`, `networks`, `magnitude_types`,
`magnitude_classes`, `depth_classes`, `eq_raw`, `eq_rejects`, `load_runs`, `roles`, `app_users`,
`role_permissions`, `alert_thresholds`, `alerts`, `user_watchlist`, `region_risk`,
`preparedness_actions`, `preparedness_plans`, `forecasts`, `prediction_eval`, `audit_log`.

![ERD](screenshots/01_erd.png)

## Data cleaning (PL/SQL, `pkg_etl`)
* Raw file read through an external table, copied as text into `eq_raw`, then validated row by row
  with `BULK COLLECT ... LIMIT 5000` and inserted with `FORALL ... SAVE EXCEPTIONS`.
* Rejected rows are kept in `eq_rejects` with the reason and a link to the raw row; a load report
  checks that rows read = rows loaded + rows rejected.

| Problem found | Decision |
|---|---|
| Non-earthquake events (mining explosions, quarry blasts, landslides): 1,395 | Rejected as `NOT_EARTHQUAKE` (rule R2), kept with reason |
| Mixed magnitude scales (mb, ml, md, mww, mwr, mw, mb_lg...) and mixed case (ml/ML) | Lower-cased; scale stored in `magnitude_types` |
| US states written as codes and full names (CA = 6,206 events, MX, NV, OR...) | 10 codes mapped to one region through `region_aliases` |
| Missing optional values (stations, gap) | Kept as NULL |
| Negative depths (down to about -3.4 km) | Real (above sea level); allowed range -10 to 800 km |
| Duplicate event ids / bad numbers / bad timestamps | Checked; rejected with a reason if found (none in this download) |
| USGS files use LF line endings, Oracle on Windows expects CRLF | External table splits records on `0x'0A'` |

![Load report](screenshots/02_load_report.png)

## Business rules (all in PL/SQL, limits in `pkg_rules`)
| Rule | Enforced by |
|---|---|
| R1 Magnitude -1 to 10, depth -10 to 800 km, valid coordinates | `pkg_checks.validate_event` + CHECK constraints (ORA-20011/12/13) |
| R2 Only real earthquakes count | ETL rejects + views/risk filter |
| R3 Earthquake at or above the region threshold (default 6.0) creates an alert; SEVERE if >= 7.0 and shallow | trigger `trg_eq_alert` |
| R4 Alert threshold must be 4.0 to 9.0, ADMIN only | `pkg_admin.set_threshold` (ORA-20014) |
| R5 Only ANALYST reviews events; a reviewed event is locked except for ADMIN | `pkg_analyst.review_event` + trigger `trg_eq_lock_reviewed` (ORA-20015) |
| R6 A plan needs a completion note; due date not in the past | trigger `trg_plan_rules` (ORA-20016/17) |
| R7 When a region's risk level rises, its preparedness plans are created | trigger `trg_risk_escalation` |

Access errors: ORA-20001 inactive account, ORA-20002 role not allowed, ORA-20003 unknown user.

![Rule broken](screenshots/03_rule_error.png)
![Inactive user and wrong role](screenshots/04_access_denied.png)

## Automatic actions (triggers) and history
1. `trg_eq_classify` - fills magnitude and depth class
2. `trg_eq_alert` - creates alerts (R3)
3. `trg_eq_region_totals` - keeps each region's event count and strongest magnitude up to date
4. `trg_eq_lock_reviewed` - blocks changes to reviewed events (R5)
5. `trg_plan_rules` - blocks completing a plan without a note, fills the completion time (R6)
6. `trg_risk_escalation` - creates preparedness plans when risk rises (R7); created 457 plans on the first run

History: 5 audit triggers write to `audit_log` (application user, action, table, key, old and new value, time),
including decisions such as REVIEW, ALERT_ACK, PLAN_COMPLETED, DEACTIVATE and SET_THRESHOLD.

![Triggers](screenshots/05_triggers.png)
![Audit log](screenshots/06_audit_log.png)

## Questions and answers
| # | Question | View |
|---|---|---|
| Q1 | Which regions had the most damaging (M5+, shallow) earthquakes? | `v_q1_damaging_by_region` |
| Q2 | Is monthly M4.5+ activity rising or falling in the busiest regions? | `v_q2_monthly_trend_top10` |
| Q3 | How do earthquakes split by depth and magnitude class? | `v_q3_depth_magnitude` |
| Q4 | Which High/Critical regions have unfinished or overdue plans? | `v_q4_open_plans` |
| Q5 | How many damaging earthquakes should each region plan for next year? | `v_q5_forecast` |

![Q1](screenshots/07_q1.png) ![Q2](screenshots/08_q2.png) ![Q3](screenshots/09_q3.png)

### Key findings
1. Where to prepare first: Indonesia had the most damaging earthquakes (839 of 9,900), followed by Russia (676), the South Sandwich Islands (576), the Philippines (521) and Japan (468).
2. Shallow earthquakes are the main danger: 78% of earthquakes (128,819 of 164,111) were shallow, and the strongest event (M8.8) was shallow; the strongest intermediate and deep events were M7.6 and M7.3.
3. Big earthquakes cause bursts: Russia's M4.5+ count went from 132-168 a year (2021-2024) to 1,868 in 2025 after the M8.8 Kamchatka earthquake, then 407 in 2026. Preparedness must cover aftershock sequences.

## Prediction
Monthly damaging earthquakes per region (60 regions with enough history). Both methods were tested on the
same 12 months (Dec 2025 - Nov 2026), trained only on earlier months:

| Method | MAE (events/month) | Chosen |
|---|---|---|
| Linear regression | 2.046 | Yes |
| 12-month moving average | 2.067 | No |

The forecast is saved in `forecasts` and used by `pkg_forecast.forecast_warnings`, which tells users
which regions need more preparedness (e.g. Philippines, Papua New Guinea: RISING). The two methods are
almost tied, so the forecast is a planning rate. Linear regression over-reacts to aftershock bursts
(Russia: 99 in the last 12 months, 294 forecast).

![Prediction](screenshots/10_prediction.png)

## Ask your system (AI)
`analysis.ipynb` connects as `EQ_READER`, which only has SELECT on five `v_ai_*` views, so it
cannot change data. A local Ollama model (`llama3`) writes one SELECT, Python checks it only uses the
allowed views, runs it, and the model answers only from the returned rows. Questions the data cannot
answer (e.g. "Will an earthquake hit Kigali tomorrow?") get "I don't have that data".

![AI](screenshots/11_ai.png)

## Interface (Option A: Streamlit website)
`app.py` is a small Streamlit website (`streamlit run app.py --theme.base light`). It only calls the PL/SQL packages
(`pkg_admin`, `pkg_analyst`, `pkg_officer`, `pkg_reports`, `pkg_forecast`); all rules and role checks stay
in PL/SQL. The page shows each procedure's DBMS_OUTPUT, and any rule or access error
(e.g. `ORA-20002: Role OFFICER cannot SET_THRESHOLD.`) in red.

Each role sees its own pages (Admin: data loads, users and roles, alert thresholds, event correction; Analyst: record and review events, alert desk, risk and forecast; Officer: watched regions, alerts, preparedness plans). Everyone has a dashboard, a read-only data explorer (as EQ_READER) and the AI page "Ask the system"; admins and analysts also see the history (audit log, alerts, triggers). Every page first asks PL/SQL whether the signed-in user may open it, and a demo switch shows other roles' pages so the database's refusals can be seen.

The same procedures can also be run directly in SQL Developer:
```sql
SET SERVEROUTPUT ON
EXEC pkg_reports.top_risk_regions(3, 10);
```
![Interface](screenshots/12_interface.png)

## Big data techniques
| Technique | Where |
|---|---|
| Schema on read | External table `stg_eq_ext` reads the CSV in place; every column as text |
| Data zones (raw, clean, gold) | `eq_raw` -> `earthquakes` -> views and the materialized view `mv_region_year_stats` |
| Batch processing | `BULK COLLECT ... LIMIT 5000` + `FORALL ... SAVE EXCEPTIONS`: memory stays flat whatever the file size |
| Partitioning and pruning | `earthquakes` partitioned by year (interval partitioning); a one-year query reads one partition (`11_big_data.sql`, EXPLAIN PLAN) |
| Pre-aggregation | Materialized view refreshed on demand (`refresh_gold_layer`) |
| Data profiling and quality metrics | `05_profile_raw.sql` before cleaning; `v_data_quality` = completeness % per column per load |
| Lineage and reconciliation | `load_id` on every row, `raw_id` on every reject; rows read = loaded + rejected |
| Idempotent loads | A load cannot be transformed twice; duplicate events are rejected |
| Window analytics | `v_rolling_activity`: rolling 12-month counts with analytic functions |
| Spatial binning | `v_ai_hotspots`: 2 x 2 degree grid cells (listed in the website) |
| Approximate queries | `APPROX_COUNT_DISTINCT`, `APPROX_PERCENTILE` compared with exact results |
| Optimizer statistics and parallel query | `DBMS_STATS.GATHER_SCHEMA_STATS`, `PARALLEL` hint |
| In-memory caching | Region ids cached in a PL/SQL associative array during the load |

## Limitations
* The risk score measures seismic hazard (how active the ground is), not how many people are exposed:
  ocean regions such as the Mid-Atlantic Ridge rate as CRITICAL although nobody lives there.
  Improvement: weight risk with public population data (e.g. World Bank).
* For famous events USGS stores the event name as the place (e.g. "2021 South Sandwich Islands
  Earthquake", "Alaska Earthquake"), so a few events form their own region.
* Forecasts are planning rates, not predictions of individual earthquakes.

## Tools used
Oracle Database XE 21c, SQL Developer, Python (pandas, matplotlib, oracledb, Streamlit), Jupyter, Ollama (llama3), Git.
