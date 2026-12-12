# GymPulse Rwanda: Smart Gym & Member Performance Tracking System

**Name:** IZERE UMWALI CHRISTA  
**Student ID:** `28285`  
**Course:** INSY 8311 Database Development with PL/SQL  

## About This Project
I built **GymPulse Rwanda** as my final PL/SQL and analytics project for a gym and fitness center system. It handles member records, membership tiers, trainers, workout sessions, automatic workout recommendations, group class bookings, equipment maintenance hours, role and account access checks, audit logs, weekly visit predictions, and a read-only Q&A helper.

### Who Uses the System
* **GYM_ADMIN:** Updates user account statuses, checks system snapshots, and manages admin tasks.
* **FITNESS_TRAINER:** Logs workout sessions, keeps an eye on member routines and training activity, and helps run sessions.
* **GYM_MEMBER:** Checks member info, books open group classes, and cancels bookings when active and within class capacity.

### Numbers From My Data & Views
* **Data Loading & Cleaning:** I loaded `staging_gym_members` into `gp_members` using `BULK COLLECT` and `FORALL`. Out of the staging rows, `14,905` members went into `gp_members`, and `99` bad or invalid rows were saved with reasons in `gp_rejected_staging_rows`.
* **Current Read-Only Views (`14,905` Active Members):**
  * **Membership Tiers:** `7,552` Standard members (average `3.15` visits a week and `105.89` minutes per session) and `7,353` Premium members (average `3.15` visits a week and `105.27` minutes per session).
  * **Group Classes:** `3` classes (`Morning Aerobic Blast`, `Kigali Power Strength`, and `Friday HIIT Burn`), with `6 / 63` spots booked (`9.5%` fill rate and `57` open spots left).
  * **Equipment Health:** `Treadmill Pro X1` (`245.0h / 250.0h`, `5h` left before maintenance), `Spin Bike Alpha` (`190.0h / 220.0h`, `30h` left), and `Olympic Squat Rack 01` (`120.0h / 300.0h`, `180h` left).

## Project Files & What Each One Does
1. `01_gympulse_schema.sql`: Creates the 12 `GP_*` tables, sequences, keys, constraints, and audit/rejection tables.
2. `02_scale_and_clean.sql`: Scales and cleans the staging data into `gp_members` using `BULK COLLECT` and `FORALL`, and logs rejected rows to `gp_rejected_staging_rows`.
3. `03_gympulse_package.sql`: Builds `gp_gympulse_pkg` for focus and routine lookups, workout plan generation with audit logging, routine checks, and batch routine audits.
4. `04_gympulse_triggers_and_reports.sql`: Adds mutating-table-safe audit triggers on `gp_members` and `gp_class_bookings`, plus reporting queries.
5. `05_roles_and_triggers.sql`: Builds `gp_access_pkg` (access and role checks, status updates, workout session logging) and triggers for booking limits/counts, equipment maintenance alerts, membership expiry updates, and automatic calorie calculation.
6. `06_views_and_interface.sql`: Creates the read-only views (`vw_gp_member_summary`, `vw_gp_class_utilization`, `vw_gp_equipment_health`, and `vw_gp_audit_activity`) and `gp_portal_pkg` for `DBMS_OUTPUT` actions.
7. `07_08_09_analytics_prediction_qa.ipynb`: Loads the views in Python, saves charts into `charts/`, lists my Task 7 findings, compares Task 8 models (**Random Forest Regressor** vs. **Ridge Regression**) and segments members, and runs Task 9 Q&A (`ask_system()`).

## How to Run Everything
1. Connect to Oracle (`localhost:1521/XEPDB1` with user `lecturer`) in SQL Developer or SQL*Plus and run `01_gympulse_schema.sql` through `06_views_and_interface.sql` in order.
2. Open `07_08_09_analytics_prediction_qa.ipynb` and run the cells from top to bottom, entering your Oracle password with `getpass` or an environment variable.
3. Check that the charts are saved in `charts/`: `tier_weekly_visits.png`, `class_fill_pct.png`, and `equipment_maintenance.png`.

## Screenshots From My Runs

### Tables & Constraints (`12` Tables)
![Tables & Constraints](Screenshots/01_constraints.png)

### Staging Load & Rejected Rows (`14,905` Loaded, `99` Rejected)
![Staging Load Report](Screenshots/02_load_report.png)

### Access Checks & Audit Log
![Access Control & Audit Log](Screenshots/03_access_audit.png)

### Triggers & Rollback (`345.0` Calories Calculated)
![Triggers in Action](Screenshots/04_triggers.png)

### Analytics Charts
![Average Weekly Visits by Membership Tier](Screenshots/05_charts_1_tier_visits.png)
![Group Class Capacity Utilization](Screenshots/05_charts_2_class_fill.png)
![Equipment Usage vs. Maintenance Threshold](Screenshots/05_charts_3_equipment_maint.png)

### Prediction Comparison & Read-Only Q&A (`ask_system()`)
![Task 8 Prediction Comparison & Engagement Segments](Screenshots/06_prediction.png)
![Task 9 Read-Only Q&A: Part 1](Screenshots/07_qa_1.png)
![Task 9 Read-Only Q&A: Part 2](Screenshots/07_qa_2.png)
![Task 9 Read-Only Q&A: Part 3](Screenshots/07_qa_3.png)
![Task 9 Custom Read-Only Q&A Tests](Screenshots/07_qa_custom.png)
