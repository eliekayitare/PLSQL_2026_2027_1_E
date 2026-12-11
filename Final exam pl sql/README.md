#  Clean Water Access Tracker

Student: ABIJURU Annabelle Marie Pierre  

ID: 28929    

# 1. Problem

Many rural families in Rwanda walk far for water or drink unsafe water. Water officers have no single system showing which districts need help most. This Oracle PL/SQL system uses real household data to flag the worst districts and track water projects there.

#  2. Data

Rwanda DHS 2019-20 households (12,949 rows) and household members (55,920 rows), NISR Microdata

World Bank SH.H2O.BASW.ZS, Rwanda basic drinking water 2000-2024 (25 rows)


 The raw DHS files are not in this repo (NISR terms). Create them with `python/extract\_dhs.py` and put `households\_raw.csv` and `members\_raw.csv` in `C:\\water\_data`.


# 3. How to Run

 -Run in order as `water\_tracker`: `01\_schema.sql` to `10\_prediction.sql`.  

 -Run `11\_ai\_reader.sql` Part A as SYSTEM, then Part B as water\_tracker.


  SET SERVEROUTPUT ON

  EXEC pkg\_load.run\_load(1);

  EXEC pkg\_load.update\_district\_stats;

  EXEC pkg\_predict.run\_prediction(3);



# Test users: 1 admin, 2 officer1, 3 analyst1, 4 citizen1, 5 officer2 (inactive).



#  4. Results

Q1: Rutsiro has the most unsafe water (49.96%).

Q2: Rural 37.2 minutes vs urban 12.5 minutes to get water.

Q3: 4,751 of 12,949 homes treat their water.

Q4: Rutsiro, Nyaruguru, Ruhango and Bugesera lack both safe water and a good toilet.

Q5: Bugesera, Nyagatare, Nyaruguru, Ruhango and Karongi are flagged with no project.


# Findings: (1) Rutsiro is the worst district: 50% unsafe water, 58% no good toilet, only 17% treat water. (2) Rural families wait 3 times longer and are 5 times more likely to use unsafe water. (3) Water and toilet problems are in different districts, so each district needs its own solution.


# Prediction: Moving average (MAE 0.058) beat linear trend (MAE 0.094). Rwanda will reach only 64.89% by 2030, far below 100%.


# The full report is in report.pdf`.


# 5. Screenshots

!\[Load report](screenshots/01\_load\_report.png)

!\[Rejected duplicates](screenshots/02\_rejected\_duplicates.png)

!\[Rule R5 blocked](screenshots/03\_rule\_r5\_blocked.png)

!\[Access blocked](screenshots/04\_access\_blocked.png)

!\[Triggers, flags and alerts](screenshots/05\_triggers\_flags\_alerts.png)

!\[History](screenshots/06\_history.png)

!\[Prediction](screenshots/07\_prediction.png)

!\[AI answers](screenshots/08\_ai.png)

