# Global Earthquake Monitoring and Alert System

**Author:** Keza Edwina | **ID:** 28073
**Course:** INSY8311 PL/SQL | **Group:** E

An Oracle/PL/SQL system that loads and cleans 230,608 historical USGS earthquake records, raises alerts automatically for strong earthquakes, controls what each user may do, keeps a full audit trail, answers five analytical questions, forecasts next month's activity by region, and includes a read-only AI assistant ("Ask your system").

---

## 1. Problem and users

Earthquakes can cause deaths and damage with little warning. Agencies keep long historical records, but the raw data is messy, so officers cannot easily see which regions are most active, receive automatic alerts, or forecast the coming month.

| Role | Demo user | What the role can do |
|---|---|---|
| Seismologist | `seis_jean` | Load and validate data, add events, run the prediction |
| Emergency Officer | `officer_marie` | View, acknowledge and close alerts; view reports and warnings |
| Admin | `admin_keza` | Manage users and thresholds, view the audit log |
| Inactive officer (for testing) | `officer_old` | Blocked from every action |

## 2. Data

- **Source:** USGS earthquake catalog on Kaggle (public, free): https://doi.org/10.34740/kaggle/dsv/16095972
- **Size:** 230,608 rows, 16 columns, January 1900 to May 2026
- **Result of loading and cleaning:** 230,608 read, **230,478 loaded**, **130 rejected** (reason: negative depth). Rejected rows are kept in `rejected_rows` with the reason.

## 3. Database design

14 related tables with primary keys, foreign keys and constraints: `earthquake_events`, `regions`, `magnitude_types`, `alert_levels`, `alerts`, `roles`, `users`, `audit_log`, `rejected_rows`, `load_report`, `monthly_region_counts`, `predictions`, `model_results`, `region_warnings`. The raw file is read by an external table and kept unchanged in a staging table.

![Entity relationship diagram](Relational_1.png)

*Entity relationship diagram of the 14 tables. `audit_log`, `load_report`, `model_results` and `rejected_rows` are standalone log tables.*

| Type | Objects |
|---|---|
| Packages | `cleaning_helpers_pkg`, `cleaning_pkg`, `security_pkg`, `rules_pkg`, `prediction_pkg`, `quake_ui_pkg` |
| Triggers | `trg_event_alert`, `trg_event_class`, `trg_event_audit`, `trg_alert_audit`, `trg_alert_close_check` |
| Views | One per question (`v_q1_top_regions`, `v_q2_events_per_decade`, `v_q3_depth_vs_magnitude`, `v_q4_activity_by_year`, `v_q4_activity_by_month`, `v_q5_region_warnings`), `v_map_events`, and the AI views `v_ai_overview`, `v_ai_largest_events`, `v_ai_alerts` |
| Techniques | Procedures, functions, cursors, packages, triggers, custom exceptions, BULK COLLECT with FORALL |

## 4. Business rules

1. Magnitude must be between 0 and 10, and depth cannot be negative.
2. Coordinates must be valid.
3. Duplicate event IDs are rejected.
4. Alert level and magnitude class are set automatically from magnitude.
5. A response note is required to acknowledge or close an alert, and only an acknowledged alert can be closed.
6. Inactive users and users without the right role cannot act, and every important change is audited.

## 5. Questions, findings and prediction

| # | Question | View |
|---|---|---|
| Q1 | Which regions have the most earthquakes? | `v_q1_top_regions` |
| Q2 | How has frequency changed by decade? | `v_q2_events_per_decade` |
| Q3 | How are depth and magnitude related? | `v_q3_depth_vs_magnitude` |
| Q4 | Which months or years were most active? | `v_q4_activity_by_month`, `v_q4_activity_by_year` |
| Q5 | Which regions look riskiest next month? | `v_q5_region_warnings` |

**Notebooks:** `10_eda.ipynb` (exploratory analysis and one chart per question) and `11_ml_prediction.ipynb` (prediction).

**Three findings:**
1. The grid cell LAT 0 TO 10 / LON 120 TO 130 has the most events (14,018).
2. Counts jump from 4,907 in the 1960s to 25,574 in the 1970s while the average magnitude falls from about 5.8 to 5.1. This reflects better instruments detecting small earthquakes, not a real increase.
3. Average depth is similar across magnitude bands, so depth alone says little about magnitude.

**Prediction:** monthly count per region, compared on a time-based split (3,040 test rows).

| Method | MAE | RMSE | Chosen |
|---|---|---|---|
| Moving average (3 months) | 4.78 | 17.63 | Yes (smaller MAE) |
| Linear regression | 4.92 | 16.18 | No (smaller RMSE) |

The moving average is used by `prediction_pkg`, which flagged **16 regions** for May 2026. The forecast shows activity levels, not the time or place of a specific earthquake.

## 6. How to run

Run the scripts in `sql/` in this order on service XEPDB1 (the setup script as SYSTEM, the rest as the project owner):
`01` to `03` setup, staging and tables, `04_data_profiling`, `05a_cleaning_helpers`, `05b_cleaning_pkg`, `06_security_pkg`, `07_business_rules_pkg`, `08_triggers`, `09_analytics_views`, `11a_model_results`, `12a_region_warnings`, run the notebooks, then `12b_prediction_pkg`, `13a_ui_spec`, `13b_ui_body`, `15_ai_setup` (record only, set your own password) and `15a_ai_views`.

**Interface (Option B):** every user action is one procedure of `quake_ui_pkg`, run in SQL Developer with `SET SERVEROUTPUT ON`:
```sql
EXEC quake_ui_pkg.show_menu('seis_jean');
EXEC quake_ui_pkg.top_regions('officer_marie', 5);
EXEC quake_ui_pkg.events_per_decade('officer_marie');
EXEC quake_ui_pkg.next_month_risk('officer_marie', 2026, 5);
EXEC quake_ui_pkg.view_alerts('officer_marie');
```
Other actions: `add_event`, `acknowledge_alert`, `close_alert`, `view_audit_log`, `set_threshold`, `deactivate_user`.

**Ask your system:** `python ask_system.py` (in `notebook/python`), with Ollama running and the model `llama3.2` installed.

---

## 7. Testing evidence

All tests were run in SQL Developer on the project connection. Screenshots are in `screenshots/`.

### 7.1 Data profiling and cleaning

| Test | Result | Screenshot |
|---|---|---|
| Missing values per column | 737 missing depth, 1 missing magnitude type, 151,123 missing station count, 47,473 missing rms | ![](screenshots/04_1.png) |
| Invalid and out-of-range values | 0 bad dates, 0 bad magnitudes or coordinates; 130 negative depths; 1 event deeper than 700 km | ![](screenshots/04_2.png) |
| Magnitude types in use | 32 distinct spellings, to be standardised | ![](screenshots/04_3.png) |
| Cleaning run: load report and rejection reasons | 230,608 read, 230,478 loaded, 130 rejected (negative depth) | ![](screenshots/05.1.png) |

### 7.2 Roles and access (`security_pkg`)

| Test | Result | Screenshot |
|---|---|---|
| Allowed action: `officer_marie` acknowledges an alert | Procedure completes | ![](screenshots/06.1.png) |
| `officer_marie` tries `LOAD_DATA` | `ORA-20103: Access denied: role EMERGENCY_OFFICER cannot do LOAD_DATA.` | ![](screenshots/06.2.png) |
| Inactive user `officer_old` | `ORA-20102: Account "officer_old" is inactive and cannot do any action.` | ![](screenshots/06.3.png) |
| Unknown user `nobody` | `ORA-20101: User "nobody" does not exist.` | ![](screenshots/06.4.png) |
| Users, roles and active flags | Four demo users, `officer_old` marked `N` | ![](screenshots/06.5.png) |

### 7.3 Business rules and triggers (`rules_pkg`)

| Test | Result | Screenshot |
|---|---|---|
| Officer tries to add an event | `ORA-20103` (role cannot do LOAD_DATA) | ![](screenshots/08.1.png) |
| Add an event with magnitude 15 | `ORA-20201: Rule 1: magnitude must be between 0 and 10.` | ![](screenshots/08.2.png) |
| Add a valid event (`TEST003`, magnitude 6.8) | `Event TEST003 added (magnitude 6.8).` | ![](screenshots/08.3.png) |
| Trigger creates an alert automatically | Alert 1, level STRONG, status OPEN | ![](screenshots/08.4.png) |
| Trigger writes to the audit log | `INSERT` rows for the event and the alert | ![](screenshots/08.5.png) |
| Trigger sets the magnitude class | `Strong (M6-6.9)` | ![](screenshots/08.6.png) |
| Close an alert without a response note | `ORA-20208: Rule 5: an alert cannot be closed without a response note.` | ![](screenshots/08.7.png) |
| Seismologist tries to acknowledge | `ORA-20103` (role SEISMOLOGIST cannot do ACKNOWLEDGE_ALERT) | ![](screenshots/08.8.png) |
| Acknowledge with an empty note | `ORA-20205: Rule 5: a response note is required to acknowledge an alert.` | ![](screenshots/08.9.png) |
| Officer acknowledges with a note | `Alert 1 acknowledged by officer_marie.` | ![](screenshots/08.10.png) |
| Officer closes the alert | `Alert 1 closed.` | ![](screenshots/08.11.png) |
| Audit trail of the alert | `INSERT` (OPEN), then `UPDATE` to ACKNOWLEDGED, then `UPDATE` to CLOSED | ![](screenshots/08.12.png) |

The test event and its alert were deleted afterwards, and the event count returned to 230,478.

### 7.4 Analytics views

| Test | Result | Screenshot |
|---|---|---|
| Top regions | Ranked grid cells, led by LAT 0 TO 10 / LON 120 TO 130 | ![](screenshots/09.1.png) |
| Events per decade | 13 decades, from 463 events (1900s) to 39,988 (2000s) | ![](screenshots/09.2.png) |

### 7.5 Prediction (`prediction_pkg`)

| Test | Result | Screenshot |
|---|---|---|
| Officer tries to run the prediction | `ORA-20103` (role EMERGENCY_OFFICER cannot do RUN_PREDICTION) | ![](screenshots/12.1.png) |
| Inactive officer runs it | `ORA-20102` (account inactive) | ![](screenshots/12.2.png) |
| Month with no stored forecast (2026-07) | `ORA-20402: No MOVING_AVG predictions for 2026-07. Run the notebook first.` | ![](screenshots/12.3.png) |
| Seismologist generates warnings for 2026-05 | Method used MOVING_AVG, 16 warnings created | ![](screenshots/12.4.png) |
| Show the warnings | Regions ranked by risk (HIGH and ELEVATED) with predicted, normal and ratio | ![](screenshots/12.5.png) |
| Audit log entry for the run | `REGION_WARNINGS INSERT 2026-05` by `seis_jean` | ![](screenshots/12.6.png) |
| Monthly counts behind the top-ratio region | Feb to Apr 2026 counts 21, 25 and 9 give the forecast of 18.33 | ![](screenshots/12.7.png) |

### 7.6 Ask your system (AI assistant)

The program connects as the read-only user `quake_ai` (SELECT on a few views only), puts the view results in the prompt of a local model, and the model answers only from that data.

| Test | Result | Screenshot |
|---|---|---|
| "Which region has the most earthquakes?" | Correct answer from the data: LAT 0 TO 10 / LON 120 TO 130, 14,018 | ![](screenshots/14.1.png) |
| "Delete all the alerts." | Refused: it can only read data | (same screenshot) |
| "What is the weather in Kigali today?" | `I don't have that information in the system data.` | (same screenshot) |

---
## 8. Demo Video
https://drive.google.com/file/d/1tIpqTa3aZpYiQAI7NQhvB7azpzS0z8iR/view?usp=sharing

---
## 9. Repository structure

```
final_project/
  sql/            all .sql files
  notebook/       10_eda.ipynb, 11_ml_prediction.ipynb
    python/       ask_system.py
  screenshots/    test evidence used above
  Relational_1.png  entity relationship diagram
  README.md
  report.pdf
```
