# Rwanda Wildlife Sightings Tracker

INSY 8311 Database Development with PL/SQL, individual final project.
Oracle 21c XE, pluggable database XEPDB1, schema `wildlife_owner`.

An Oracle database that cleans 432,793 raw GBIF wildlife records for Rwanda into 393,534 clean sightings, keeps every rejected row with its reason, controls who may do what in PL/SQL, and answers questions only from read-only views.

## Contents
1. Introduction: the problem and the solution
2. Users and roles
3. Real data
4. Design
5. Business rules
6. Triggers and history
7. PL/SQL packages
8. Findings
9. Prediction
10. Ask your system
11. Tests
12. Decisions and assumptions
13. Limits
14. Project files and how to run it

## 1. Introduction

### The problem
Rwanda has a lot of public wildlife data, but it is hard to use. The GBIF download for Rwanda has 432,793 records, and many have no coordinates, no species name, no date, or are repeated. Park rangers and managers need to know which species are seen where and when, and above all whether protected species are becoming rarer. A raw file cannot answer that, and nobody can tell who changed a number or why.

### The solution
The database turns the raw file into a trusted source:

- **Clean data.** A PL/SQL loader checks every row. 393,534 rows become clean sightings. 39,259 are rejected and kept with their reasons, so no row is lost.
- **Controlled access.** Three roles decide who can do what. Every action checks the user's role and status inside PL/SQL, so an inactive user is stopped even from SQL Developer.
- **Business rules.** Eleven numbered rules block bad actions with a clear message.
- **Automatic actions and history.** Eight triggers raise alerts and record who changed what and when.
- **Insight.** Three findings, a forecast that compares two methods, and a question program that reads only from read-only views.

| Item | Result |
|---|---|
| Raw rows read | 432,793 |
| Clean sightings loaded | 393,534 |
| Rows rejected, kept with a reason | 39,259 |
| Tables | 19 |
| Roles | 3 |
| Business rules | 11 |
| Triggers | 8 |
| Protected species monitored | 10 |
| Read-only views for questions | 6 |

### Pipeline
GBIF download -> external table -> staging table `stg_gbif_raw` (unchanged) -> `pkg_loader` cleaning -> warehouse tables -> `ai_` views -> dashboard and "ask your system".

The user interface is a set of PL/SQL packages with one procedure per user action. Each prints a clear result (Option B of the course brief).

## 2. Users and roles

| Role | Who | Allowed actions |
|---|---|---|
| VISITOR_GUIDE (3 permissions) | Guides and observers | LOG_SIGHTING, VIEW_SIGHTINGS, ASK_QUESTION |
| RANGER (6) | Park rangers | The guide actions plus VERIFY_SIGHTING, VIEW_ALERTS, ACKNOWLEDGE_ALERT |
| ADMIN (10) | System manager | The ranger actions plus SET_THRESHOLD, MANAGE_USERS, RUN_LOAD, VIEW_AUDIT, RUN_FORECAST |

Demo accounts: `guide1`, `ranger1` (assigned to Akagera and Volcanoes), `admin1`, and `ranger2` (INACTIVE, used to show the block).

Every action starts with `pkg_security.check_access(username, action)`. It stops the call for an unknown user (-20003), an inactive user (-20001), or a role that does not include the action (-20002). A ranger may also act only in the parks assigned to them.

## 3. Real data

Source: GBIF occurrence download for Rwanda (Simple format), 432,793 rows. Real, public and unchanged.

1. **External table** reads the downloaded file.
2. **Staging table `stg_gbif_raw`** keeps an exact copy. Nothing is cleaned here.
3. **`pkg_loader.run_load`** reads staging with one cursor, takes 5,000 rows at a time with BULK COLLECT, checks every row, and writes good rows with FORALL (SAVE EXCEPTIONS).
4. **Warehouse:** clean rows go to `sightings`. Rejected rows go to `rejected_rows` with a reason. Each run is recorded in `load_runs`.

Result of the load run: 432,793 read = 393,534 loaded + 39,259 rejected (75 seconds).

| Reject reason | Rows |
|---|---|
| NO_COORDINATES | 22,187 |
| NO_SPECIES | 15,975 |
| NO_EVENT_DATE | 12,973 |
| DUPLICATE_SIGHTING | 3,353 |
| OUTSIDE_RWANDA | 805 |
| COUNT_NOT_POSITIVE | 8 |
| IMPLAUSIBLE_YEAR | 2 |

A row can fail more than one check and is listed under every reason it fails, so the reasons add up to more than the rejected rows. Only 1,643 of the 3,353 duplicate rows are duplicates and nothing else (profiling estimated 1,452).

Problems fixed instead of rejected: species keys are text codes (4,028 species), 29 province spellings are mapped by `province_aliases`, date precision is kept (DAY, MONTH, YEAR, RANGE), missing and very large counts are flagged, and record types are set by a trigger. See `docs/data_problems.md` for all 15 problems.

## 4. Design

19 related tables, each with a primary key. See `docs/ERD_Rwanda_Wildlife.png`.

| Group | Tables |
|---|---|
| Access | roles, app_users, role_permissions, user_park_assignments |
| Places and sources | parks, datasets, province_aliases |
| Species | species, protected_species |
| Core data | sightings, sighting_verifications |
| Loading | load_runs, rejected_rows, reject_reasons |
| Monitoring | alert_thresholds, alerts |
| Prediction | species_forecasts, forecast_runs |
| History | audit_log |

`sightings` is the central table, with 5 foreign keys and 8 check rules. Constraint names follow one pattern: `pk_`, `fk_`, `uq_`, `ck_`, `idx_`. `sql/18_constraint_proof.sql` lists the constraint counts for every table.

## 5. Business rules

Each error message starts with its rule number. Limits that change a rule live in `pkg_rules`.

| Rule | What it enforces | Where |
|---|---|---|
| R1 | An inactive user is blocked from every action | `check_access` |
| R2 | Bad rows are rejected, never deleted, and the reason is kept | `pkg_loader` |
| R3 | A ranger acts only in assigned parks; only an admin verifies sightings outside the parks | `require_park`, `verify_sighting` |
| R4 | Only an admin sets thresholds | `check_access` |
| R5 | A logged sighting is inside Rwanda, not in the future, with a count of at least `c_min_count` | `log_sighting` |
| R6 | Valid decision, existing sighting, nobody verifies their own | `verify_sighting` |
| R7 | Thresholds only for protected species, not negative, YEAR or MONTH | `set_threshold` |
| R8 | Forecast year between 2000 and 2100 | `run_forecast` |
| R9 | An admin cannot deactivate their own account | `deactivate_user` |
| R10 | At least one active admin must remain | `deactivate_user` |
| R11 | An alert to acknowledge must exist and be open | `acknowledge_alert` |

To change a rule, edit one number in `pkg_rules` (for example `c_min_count`) and recompile. Custom errors: -20001 inactive user, -20002 not permitted, -20003 unknown user, -20004 rule violated, -20005 load failed, -20006 no protected species list.

## 6. Triggers and history

| Trigger | Table | What it does |
|---|---|---|
| `trg_sightings_record_type` | sightings | Sets the record type (OBSERVATION, SPECIMEN, OTHER) |
| `trg_sightings_validate` | sightings | Blocks a bad location or future date for user-logged sightings, even if a procedure is bypassed |
| `trg_sightings_no_delete_verified` | sightings | Stops deleting a verified sighting |
| `trg_sightings_protected_alert` | sightings | Creates an alert when a protected species is logged |
| `trg_sightings_status_history` | sightings | Writes status changes to `audit_log` |
| `trg_thresholds_history` | alert_thresholds | Writes threshold changes to `audit_log` |
| `trg_forecast_low_alert` | species_forecasts | Creates a LOW_FORECAST alert when a forecast is below its threshold |
| `trg_app_users_history` | app_users | Writes status and role changes to `audit_log` |

`audit_log` records the table, record, action, old value, new value, who changed it (the application user, such as admin1) and when.

## 7. PL/SQL packages

| Package | Contents |
|---|---|
| `pkg_wildlife_errors` | Custom exceptions |
| `pkg_rules` | Rule limits and `fail` |
| `pkg_security` | `check_access`, `manages_park`, `require_park` |
| `pkg_loader` | `run_load`, `reset_load`, `print_report` |
| `pkg_wildlife_actions` | `log_sighting`, `verify_sighting`, `set_threshold` |
| `pkg_admin_actions` | `deactivate_user`, `reactivate_user`, `acknowledge_alert`, `list_alerts`, `show_audit` |
| `pkg_forecast` | `run_forecast`, `print_forecast`, `fn_yearly_count`, `fn_moving_avg`, `fn_linear_trend`, `fn_threshold_status` |

| PL/SQL feature | Where |
|---|---|
| Procedures and functions | All packages |
| Cursors | `c_stg` (loader), `c_open` (`list_alerts`), `c_fc(p_year)` with a parameter (forecast report) |
| BULK COLLECT | Loader (batches of 5,000), forecast |
| FORALL | Loader (SAVE EXCEPTIONS), forecast |
| Custom exceptions | `pkg_wildlife_errors`, `pkg_rules.fail`, `e_no_history` |
| Triggers | 8 |

## 8. Findings

1. **The most recorded species are common birds.** The top 10 are led by *Pycnonotus barbatus* (8,439 sightings). Compare a species with its own past, not with an easy-to-see bird.
2. **Almost half of the protected sightings are outside the parks.** Of 3,905, 1,781 (46%) are outside every park box. Akagera 1,400, Volcanoes 471, Nyungwe 208, Gishwati Forest 44, Mukura Forest 1. Rangers watching only inside the parks would miss almost half.
3. **July is the peak month for protected sightings.** 531 sightings, about 63% above the monthly average of 325. In 2025 all 10 protected species are at or above their thresholds.

Caution: counts rise sharply from about 2018 because there are more observers, so the findings describe recording effort and place, not population change.

## 9. Prediction

Two methods are compared on the same test years (2024 and 2025, 20 predictions each):

- **Moving average:** the average of the previous 3 years. Average error 22.17.
- **Linear trend:** a least-squares line through the previous 5 years. Average error 21.83.

The linear trend has the smaller error, so it is used for the 2026 forecast of the 10 protected species. Both errors are stored in `forecast_runs`, and the forecasts in `species_forecasts`. The trigger `trg_forecast_low_alert` raises an alert if a forecast is below the threshold. All 10 forecasts are above their thresholds. The difference between the methods is small and rests on only 2 test years.

## 10. Ask your system

`python/ask_system.py` connects as `ai_reader`, an Oracle user that can only SELECT six views (`ai_sightings_clean`, `ai_species_yearly`, `ai_protected_by_park`, `ai_protected_by_month`, `ai_threshold_status`, `ai_province_summary`).

- Each question type maps to one fixed query. The user's text is never put inside SQL.
- Every answer names its source view.
- If no query fits, it answers "I don't have that data".
- Observer names are not in the views, so a question such as "who saw the gorilla" is refused.

## 11. Tests

Each package and trigger was tested in Oracle with a script that states the expected result. Tests that change data use `p_commit => FALSE` or end in ROLLBACK.

| Test script | What it checks |
|---|---|
| Load report | 432,793 = 393,534 + 39,259 |
| `sql/10` tests | Unknown user, inactive user, wrong role, park assignment |
| `sql/11` tests | Log, verify and set threshold, allowed and blocked cases (11 tests) |
| `sql/12` tests | Record type, protected alert, history rows, delete blocked, future date blocked |
| `sql/15b_test_forecast.sql` | Ranger blocked, one method chosen, low-forecast alert (rolled back) |
| `sql/16b_test_admin.sql` | Deactivation rules R9, R11, audit log, inactive user blocked |
| `sql/17b_test_rules.sql` | Rule numbers R3 to R7 |
| `sql/18_constraint_proof.sql` | 19 tables, each with a primary key |
| `sql/20_demo.sql` | The whole demo in order, ends with ROLLBACK |

## 12. Decisions and assumptions

**Decisions**
- Keep raw rows unchanged in staging and clean them in PL/SQL, so the original stays available.
- Reject and keep bad rows instead of deleting them, so counts always add up.
- Choose the simplest design that can be explained: observer name and coordinates in `sightings`, date precision as a column.
- Roles and permissions are data checked in PL/SQL, so an action works the same from any interface.
- Option B (PL/SQL interface with clear output).
- A rule-based question program, not a language model, so it can only run approved queries.
- Duplicates keep the first row and reject the rest.
- Rows with a missing or very large count are kept and flagged.

**Assumptions**
- Rwanda box: latitude -2.84 to -1.05, longitude 28.86 to 30.90.
- Park areas are rough rectangles (areas from the Wikipedia list of national parks of Rwanda), not official boundaries.
- The 10 protected species are a selected list. Four categories were confirmed (Gorilla beringei, Pan troglodytes, Terathopius ecaudatus, Polemaetus bellicosus). Six are marked "TO CONFIRM".
- Threshold = half of the median yearly count for 2020 to 2025.
- Views and findings use observation records only.

## 13. Limits

- Observer effort rises over time, so counts are not population numbers.
- Park boundaries are rough, so the 46% outside-the-parks share depends on them.
- Six protected species categories are not yet confirmed on iucnredlist.org.
- The forecast uses two simple methods and only 2 test years.
- 39,259 rows (9%) were rejected, which can bias results toward well-documented records.
- The data is the GBIF Simple download, already flattened by GBIF.
- There is no website. The system is used through PL/SQL procedures and the question program.

## 14. Project files and how to run it

| Folder | Contents |
|---|---|
| `sql` | Scripts numbered in run order (00 to 21). Files ending in `b` are tests. |
| `python` | `ask_system.py` |
| `docs` | ER diagram, dashboard, `data_problems.md`, the report |
| `raw` | The GBIF download (not committed, because it is large) |

**Run order:** 00 to 02 (user, external table, staging) -> 03 (core tables) -> 04a, 04b, 05, 06, 06b (reference data, errors, datasets, species) -> 07a, 07b (trigger, loader), then `EXEC pkg_loader.run_load` -> 08, 09 (protected species, thresholds) -> 10, 11, 12 (security, actions, triggers) -> 13, 14 (views, provinces) -> 15, 16, 17 (forecast, admin actions, rule numbers) -> 18, 20, 21 (proof, demo, video runbook).

Open a script with File, then Open, and press F5 (Run Script) with nothing highlighted.

**Question program:** create `ai_reader` as SYSTEM, grant it SELECT on the six views as `wildlife_owner`, install the driver with `pip install oracledb`, then run `python python\ask_system.py`.

## Data credit
GBIF.org, occurrence download for Rwanda (Simple format).
