# Clean Water Access Tracker

**Student:** ABIJURU Annabelle Marie Pierre  
**ID:** 28929

## 1. Problem

Many rural families in Rwanda walk far for water or drink unsafe water. Water officers have no single system showing which districts need help most. This Oracle PL/SQL system uses real household data to flag the worst districts and track water projects there.

## 2. Data

- Rwanda DHS 2019-20 households (12,949 rows) and household members (55,920 rows), NISR Microdata
- World Bank SH.H2O.BASW.ZS, Rwanda basic drinking water 2000-2024 (25 rows)

The raw DHS files are not in this repo (NISR terms). Create them with `python/extract_dhs.py` and put `households_raw.csv` and `members_raw.csv` in `C:\water_data`.

## 3. How to Run

- Run in order as `water_tracker`: `01_schema.sql` to `10_prediction.sql`.
- Run `11_ai_reader.sql` Part A as SYSTEM, then Part B as `water_tracker`.

```sql
SET SERVEROUTPUT ON
EXEC pkg_load.run_load(1);
EXEC pkg_load.update_district_stats;
EXEC pkg_predict.run_prediction(3);
```

**Test users:** 1 admin, 2 officer1, 3 analyst1, 4 citizen1, 5 officer2 (inactive).

## 4. Results

- **Q1:** Rutsiro has the most unsafe water (49.96%).
- **Q2:** Rural 37.2 minutes vs urban 12.5 minutes to get water.
- **Q3:** 4,751 of 12,949 homes treat their water.
- **Q4:** Rutsiro, Nyaruguru, Ruhango and Bugesera lack both safe water and a good toilet.
- **Q5:** Bugesera, Nyagatare, Nyaruguru, Ruhango and Karongi are flagged with no project.

**Findings**

1. Rutsiro is the worst district: 50% unsafe water, 58% no good toilet, only 17% treat water.
2. Rural families wait 3 times longer and are 5 times more likely to use unsafe water.
3. Water and toilet problems are in different districts, so each district needs its own solution.

**Prediction:** Moving average (MAE 0.058) beat linear trend (MAE 0.094). Rwanda will reach only 64.89% by 2030, far below 100%.

The full report is in `report.pdf`.

## 5. Screenshots

**ER diagram**

![ER diagram](screenshots/00_er_diagram.png)

**Load report**

![Load report](screenshots/01_load_report.png)

**Rejected duplicates**

![Rejected duplicates](screenshots/02_rejected_duplicates.png)

**Rule R5 blocked**

![Rule R5 blocked](screenshots/03_rule_r5_blocked.png)

**Access blocked**

![Access blocked](screenshots/04_access_blocked.png)

**Triggers, flags and alerts**

![Triggers, flags and alerts](screenshots/05_triggers_flags_alerts.png)

**History**

![History](screenshots/06_history.png)

**Prediction**

![Prediction](screenshots/07_prediction.png)

**AI answers**

![AI answers](screenshots/08_ai.png)
