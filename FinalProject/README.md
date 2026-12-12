# Youth Jobs Tracker

**Student:** Keza Uluat Kendra (29083)
**Course:** INSY 8311 Database Development with PL/SQL, AUCA
**Instructor:** Elie Kayitare

An Oracle and PL/SQL database that uses real NISR survey data to show where youth unemployment is highest in Rwanda, lets district officers create training programs where they are needed most, lets young people join programs in their district, and predicts next year's youth unemployment to warn officers early.

## The problem
Many young people in Rwanda finish school and still cannot find work. Youth unemployment is higher than adult unemployment, and some districts and groups are hit much harder than others. Officers need a simple way to see where the problem is biggest and to act there first.

## Data
| Item | Detail |
|---|---|
| Source | NISR, Rwanda Labour Force Survey 2023: https://microdata.statistics.gov.rw/index.php/catalog/110 |
| Rows | 71,849 (one row per person), 14 of 239 columns used |
| Extra history | LFS 2022 (catalog 104) and LFS 2024 (catalog 114), used for the prediction |
| Youth | Age 16 to 30. Rates use the survey weight, the same way NISR does |

## Users and roles
| Role | Can do |
|---|---|
| Job seeker | See own district and open programs, enroll in own district |
| District officer | Create and close programs in own district only |
| Policy analyst | View reports, run the prediction |
| Admin | Activate / deactivate users, load data, view reports |

## How to run (in this order)
| File | Run as | What it does |
|---|---|---|
| `00_create_user.sql` | system | Creates `youth_jobs`, `ai_reader` and the data directory |
| `01_tables.sql` | youth_jobs | 17 tables with PK, FK and CHECK constraints |
| `02_staging.sql` | youth_jobs | External table reads the CSV into `STG_LFS` |
| `03_load_clean.sql` | youth_jobs | `pkg_load`: cleaning with BULK COLLECT + FORALL, rejects, load report |
| `04_roles_access.sql` | youth_jobs | Roles, permissions, users, `pkg_rules`, `pkg_access` |
| `05_views_stats.sql` | youth_jobs | Views for the 5 questions, `pkg_stats` |
| `06_triggers.sql` | youth_jobs | 5 automatic actions + 3 audit triggers |
| `07_pkg_youth.sql` | youth_jobs | Option B: one procedure per user action |
| `08_demo_tests.sql` | youth_jobs | Tests every rule, role, trigger and the history |
| `09_prediction.sql` | youth_jobs | 2022-2024 history, 2 prediction methods, alerts (`pkg_predict`) |
| `10_ai_views.sql` | youth_jobs | Read-only `v_ai_` views for the AI |
| `analysis.ipynb` | Python | Charts, 3 findings, prediction chart, AI questions |

Before `02_staging.sql`, copy the CSV into the Oracle container:
```
docker exec oracle-xe mkdir -p /opt/oracle/lfs_data
docker cp data/lfs2023_staging.csv oracle-xe:/opt/oracle/lfs_data/
```

## Database design
18 tables: PROVINCES, DISTRICTS, PERSONS, EDUCATION_LEVELS, OCCUPATIONS, ROLES, ROLE_PERMISSIONS, APP_USERS, TRAINING_PROGRAMS, ENROLLMENTS, DISTRICT_ALERTS, DISTRICT_YEAR_STATS, DISTRICT_PREDICTIONS, PREDICTION_EVAL, AUDIT_LOG, STG_LFS, LOAD_RUNS, LOAD_REJECTS.

![Tables and constraints](screenshots/01_tables.png)

## Data cleaning
| Problem found | Rows | Decision |
|---|---|---|
| Same person visited in more than one quarter | 29,795 | `DUPLICATE_PERSON`, first visit kept |
| Under 16 with no labour status | 14,776 | `UNDER_WORKING_AGE` |
| Aged 14-15 but with a "16+" labour status | 1,914 | `AGE_STATUS_MISMATCH` (breaks rule 1) |
| Very long hours (85-120 a week) | 75 | Kept, `long_hours_flag = 'Y'` |
| Underscores / extra spaces in occupations | many | Cleaned with TRIM and REPLACE |
| Original CSV not valid UTF-8 | whole file | Used the Stata file from the same download |

Load report: **71,849 read, 25,364 loaded, 46,485 rejected** (all kept in `LOAD_REJECTS` with the reason).

![Load report](screenshots/02_load_report.png)

## Business rules
| # | Rule | Error |
|---|---|---|
| 1 | Age 16 or older to have a labour status | CHECK / load reject |
| 2 | One district per person, one province per district | Foreign keys |
| 3 | Hours worked between 0 and 168 | CHECK / load reject |
| 4 | Officer only manages programs in own district | ORA-20011 |
| 5 | Program only in a district with youth unemployment above 10% | ORA-20012 (trigger) |
| 6 | Survey data cannot be changed or deleted, every change recorded | ORA-20020 (trigger) |

Access: inactive account ORA-20001, role not allowed ORA-20002. All limits live in `pkg_rules`, so a rule can be changed in one place.

![Rule errors](screenshots/03_rule_errors.png)

## Automatic actions and history
- `trg_program_rule5`: blocks a program in a district not above the limit
- `trg_enroll_count`: adds 1 to filled places on each enrollment
- `trg_program_full`: sets status FULL when all places are taken
- `trg_prediction_alert`: creates an alert when a district is predicted to get worse
- `trg_persons_protect`: blocks changes and deletes on survey data
- History: `trg_audit_programs`, `trg_audit_users`, `trg_audit_enrollments` write who, what and when into `AUDIT_LOG`

![Triggers](screenshots/04_triggers.png)
![Audit history](screenshots/05_audit_log.png)

## Answers and charts
![Q1 districts](charts/q1_districts.png)
![Q2 education](charts/q2_education.png)
![Q3 sex by province](charts/q3_sex_province.png)
![Q4 occupations](charts/q4_occupations.png)

## 3 findings
1. **Young women are much more affected than young men:** 23.6% vs 17.6% nationally, and in Kigali City 23.1% vs 12.8%.
2. **More school does not always mean a job:** upper secondary graduates have the highest rate (28.9%), higher than youth with no education (17.3%).
3. **The problem is concentrated in the South and West:** Gisagara (35.7%) and Rusizi (35.1%) have about 2.5 times the rate of Gatsibo (14.2%).

## Prediction
| Method | Error predicting 2024 from 2022-2023 (MAE) | |
|---|---|---|
| Moving average (last 2 years) | 4.98 points | **Chosen** |
| Linear trend (REGR_SLOPE / REGR_INTERCEPT) | 7.10 points | |

2025 predictions are saved for all 30 districts, and the trigger created **22 alerts** for districts predicted to get worse. Highest: Rusizi 30.6%, Nyamasheke 29.2%, Gisagara 29.1%.

![Prediction chart](charts/prediction_2025.png)
![Prediction output](screenshots/06_prediction.png)

## Ask your system (AI)
The notebook connects as `ai_reader`, which can only SELECT from the `v_ai_` views (a DELETE gives ORA-01031). The data is given to a free local model (Ollama, llama3.2) with the rule to answer only from that data.

![AI answers](screenshots/07_ai_answers.png)

## Git history
![Git log](screenshots/08_git_log.png)

## Report
See `29083_keza_kendra_report.pdf`.

## Menu (Option B interface)

In SQL Developer, as youth_jobs:

1. Open `menu/login.sql`, press F5 and type a username.
2. Open `menu/menu.sql`, press F5 and choose an option (0-9).

Each option calls one `pkg_youth` procedure. Every action first runs `pkg_access.check_access`, which checks that the user exists, is ACTIVE and that their role is allowed. Only the admin can reload the data (`pkg_youth.reload_data`).

| Username | Role |
|---|---|
| admin_eric | ADMIN |
| officer_gasabo | DISTRICT_OFFICER |
| analyst_grace | POLICY_ANALYST |
| seeker_diane | JOB_SEEKER |
| officer_musanze | DISTRICT_OFFICER (INACTIVE, blocked) |
