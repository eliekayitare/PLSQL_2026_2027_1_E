# DeadlineRescue

**University assessment deadline monitoring and academic support system**
INSY 8311 - Database Development with PL/SQL - Final project
Student: Luce Clemence Uwimpuhwe (20251IMA036)
 
---

## 1. The problem

University students may submit assessments late, while lecturers struggle to spot repeated delays across many groups of students and cannot always offer support in time. DeadlineRescue analyses submission patterns, tracks reminders and support cases, and helps lecturers decide where follow-up is needed. The system is designed so it could be adapted to universities in Rwanda such as AUCA.

**Users and roles**

 Role and Can do 

 Student : see only their own deadlines, progress and reminders; request support 
 Lecturer : see their own courses' deadlines, students falling behind, frequent late submitters and at-risk students; change deadlines; update support cases 
 Administrator : activate/deactivate accounts, set the system date, generate and send reminders, see a system summary 

## 2. Data

**Source:** Open University Learning Analytics Dataset (OULAD), The Open University, UK - public, anonymised, CC BY 4.0 ([UCI OULAD](https://archive.ics.uci.edu/dataset/349/open+university+learning+analytics+dataset)).

 File, Rows and what they are Used for 

 courses.csv (22) : module presentations 
 assessments.csv (206) : deadlines 
 studentInfo.csv  (32,593) :  student background, final result 
 studentRegistration.csv  (32,593) : registrations  withdrawals 
 studentAssessment.csv  (173,912) : submissions 

OULAD stores dates as day numbers from the start of each presentation. Each presentation was given a start date (`B` = 1 February, `J` = 1 October of its year) and all dates were converted to real dates. The system runs on a pretend "today" stored in `SETTINGS` (18-NOV-2014), so deadlines, reminders and progress behave as if the 2014J courses were running now. The admin can move this date.

## 3. How to run

Run the SQL files in order in SQL Developer (connected as the project user), then the notebook.

  #  File and What it does 

 1. `01_staging_tables_and_data_imports.sql` : 5 staging tables (all text) + CSV import 
 2. `02_clean_tables.sql` : 13 clean tables with PK, FK, CHECK, UNIQUE, NOT NULL 
 3. `03_seed_data.sql` : roles, admin, 7 lecturers, system date 
 4.  `04_cleaning_and_loading_data.sql` : PL/SQL cleaning and loading + `load_pkg` 
 5.  `05_triggers.sql` : `session_pkg`, automatic triggers, history 
 6. `06_packages.sql` : `student_pkg`, `lecturer_pkg`, `admin_pkg` (the user interface) 
 7. `07_views.sql` : views for the questions, charts, prediction and the AI 
 8. `deadline_rescue.ipynb` : answers, charts, findings, prediction, "Ask your system" 


Full reload of the data at any time (about 90 seconds):

```sql
set serveroutput on
exec load_pkg.reset_all;
exec load_pkg.load_all;
```

## 4. Database design

13 tables: `COURSES`, `STUDENTS`, `REGISTRATION`, `ASSESSMENTS`, `SUBMISSIONS`, `ROLES`, `USERS`, `REMINDERS`, `SUPPORT`, `PREDICTIONS`, `HISTORY`, `REJECTED_ROWS`, `SETTINGS`, plus 5 staging tables.

- `STUDENTS` holds the person; 
- `REGISTRATION` holds one row per student per course (a student can take several courses).
- `USERS` holds every login (students, lecturers, admins) with role and status; 
- `STUDENTS.user_id` links a student to their account.
- `SUBMISSIONS` links to `REGISTRATION`, so a submission always belongs to a registration in the same course as its assessment.

![Database diagram](screenshots/01_erd.png)

## 5. Data cleaning

Raw files are loaded into staging tables (all columns as text), then PL/SQL procedures move clean rows into the final tables (clean tables). Bad rows are stored in `REJECTED_ROWS` with the reason.

 Problem found and Decision 

- Hidden characters from the CSV files
  Checked for invisible line-break characters. None were found.

- The same student appears several times
  A student has one row per course they took (3,808 extra rows), and some details changed between courses.
  → Kept one row per student, using their most recent course.

- The same value written two ways
  The deprivation band appeared as both `10-20` and `10-20%`.
  → Changed `10-20` to `10-20%` so all bands look the same.

- Missing deprivation band (971 students)
  → Kept the students and left the band empty. No rule needs it.

- Missing registration date (45 registrations)
  → Kept them and left the date empty.

- Empty "unregistration" date (22,521 registrations)
  → Not a problem: it means the student never withdrew.

- Unrealistic credits (35 registrations above 300 credits)
  → Kept them, but flagged them as outliers in the load report.

- Exams with no date (11 exams)
  → Set the date to the last day of the course, as the OULAD documentation explains.

- Submissions with no score (173)
  → Kept them as "not graded yet".

- Submissions made after the student had left the course (588)
  → Rejected them (rule 6) and saved them with the reason in `REJECTED_ROWS`.

- "Banked" submissions (1,909)
  These were carried over from an earlier run of the course, so their dates don't belong to this course.
  → They are never counted as late.

- Quiz (CMA) deadlines that are not real
  Almost every weighted CMA showed as "late", always by exactly 2, 3, 5 or 6 days, so their dates are not real deadlines.
  → Lateness and progress are measured on TMAs only(tutor-marked assignments with real deadlines).

Result

 Table and Rows loaded 

 Courses : 22 
 Students : 28,785 
 Registrations : 32,593 
 Assessments : 206 
 Submissions : 173,324 

No row was lost: 173,324 submissions loaded + 588 rejected = 173,912 rows in the original file.

![Load report](screenshots/02_load_report.png)

## 6. Business rules, roles and access in PL/SQL

Every action starts with `session_pkg.set_user`, which refuses unknown or inactive accounts, then checks the role.

 #  Rule and Where it is enforced 

 - Rule 1 : a submission must belong to a valid registration and assessment in the same course  load + foreign keys 
- Rule 2 : score between 0 and 100  CHECK constraint 
- Rule 3 : inactive users are denied access  `session_pkg.set_user` (error -20002) 
- Rule 4 : students only see their own records  `student_pkg` (no parameter to ask for someone else; -20021) 
- Rule 5 : only the authorised lecturer updates support cases  `lecturer_pkg.check_course` / `update_case` (-20031) 
- Rule 6 : a student must be enrolled before submitting  load (588 rejected) 
- Rule 7-8 : late / on time and days late calculated from the dates  `trg_submissions_late` 
- Rule 10 : nothing is overdue before its deadline, views and packages count only deadlines before "today" 
- Rule 11 : only the course's lecturer can change a deadline `trg_deadline_authorised` (-20011 / -20012 / -20013) 
- Rule 12 : when a deadline changes, pending reminders move with it `trg_deadline_reminders` 

![Rule errors](screenshots/03_rule_errors_1.png )
[Rule errors](screenshots/03_rule_errors_2.png ) 

# Automatic actions (triggers)

 # Trigger and What it does 

1. `trg_submissions_late`: fills in `is_late` and `days_late` automatically every time a submission is added or changed (rules 7 and 8).

2. `trg_deadline_reminders`: when a deadline changes, moves all pending reminders for it by the same number of days (rule 12).

3. `trg_auto_support`: opens a support case for the lecturer when a student reaches 3 late TMAs. It is a compound trigger, which avoids Oracle's "mutating table" error.

4. `trg_deadline_authorised`: blocks a deadline change by anyone except that course's lecturer, even if the change is typed directly in SQL Developer (rule 11).

5. `trg_hist_assessments`, `trg_hist_support`, `trg_hist_users`, `trg_hist_submissions` (history): record who changed what (old value → new value) and when, for deadlines, support cases, user status and scores.

![Triggers](screenshots/04_triggers_1.png)
[Triggers](screenshots/04_triggers_2.png)
![History](screenshots/05_history.png)

## 7. Using the system (Option B: PL/SQL interface)

One package per role, one procedure per user action, clear results with `DBMS_OUTPUT`.

# Package and Procedures 

1. `student_pkg` (what a student can do): `my_deadlines`, `my_progress`, `my_reminders`, `request_support`.

2. `lecturer_pkg` (what a lecturer can do): `my_courses`, `upcoming_deadlines`, `students_falling_behind`, `frequent_late`, `at_risk_students`, `change_deadline`, `my_cases`, `update_case`.

3. `admin_pkg` (what an administrator can do): `set_user_status`, `set_today`, `generate_reminders`, `send_due_reminders`, `system_summary`.

```sql
exec student_pkg.my_deadlines('STU_24734');
exec student_pkg.my_progress('STU_24734');
exec lecturer_pkg.students_falling_behind('LEC_AAA', 'AAA', '2014J');
exec lecturer_pkg.at_risk_students('LEC_CCC', 'CCC', '2014J');
exec admin_pkg.system_summary('ADMIN1');
```

![Student package](screenshots/06_student_pkg.png)
![Lecturer package](screenshots/07_lecturer_pkg_1.png)
![Lecturer package](screenshots/07_lecturer_pkg_2.png)
![Admin package](screenshots/08_admin_pkg_1.png)
![Admin package](screenshots/08_admin_pkg_2.png)

## 8. Answers to the questions (today = 18-NOV-2014)

 # Question and Answer 

1. Which assessments have deadlines in the next 7 days?
   ->Three TMAs: FFF-2014J due 22 Nov (218 of 1,817 students have submitted so far), AAA-2014J due 24 Nov (21 of 344) and BBB-2014J due 24 Nov (246 of 1,771).

2. Which course am I falling behind in?
   ->Each student checks this with `student_pkg.my_progress`. For example, STU_24734 in AAA-2014J has had 1 TMA due, submitted it late, and has an average of 41, so they are on track.

3. Can DeadlineRescue remind me before an assignment is due?
   ->Yes. 3,457 reminders were created 3 days before each deadline for students who had not submitted yet (for example, STU_24734 on 21 Nov for the TMA due 24 Nov). If a deadline changes, the reminders move with it automatically.

4. Which students are falling behind?
   ->1,037 of the 6,507 students in running courses (15.9%). The most are in CCC-2014J: 601 of its 1,908 students (31.5%).

5. Which students frequently submit late and may need support?
   ->Lecturers see them with `lecturer_pkg.frequent_late` (view `v_late_submitters`). When a student reaches 3 late TMAs, a support case opens automatically for their lecturer.

## 9. Findings

1. About 1 in 6 TMAs is late, and AAA is the worst module and getting worse. 17.0% of weighted TMA submissions are late, by 8.3 days on average. By course it ranges from 13.8% (EEE-2014J) to 29.1% (AAA-2014J); AAA rose from 23.6% (2013J) to 29.1% (2014J).
2. Lateness follows deprivation. Students from the most deprived areas (IMD 0-10%) are late in 20.6% of TMAs, against 13.6% for the least deprived (90-100%), with average scores of 69 vs 76; almost every band in between follows the same order.
3. Students with a disability are late more often: 23.2% vs 16.4%, average score 70.2 vs 73.4.

These are associations, not causes: they show who to prioritise for reminders and support.

![Finding 1](screenshots/09_finding1.png)
![Finding 2](screenshots/10_finding2.png)
![Finding 3](screenshots/11_finding3.png)

## 10. Prediction

**Question:** will a student's next TMA be late? Two methods, trained on finished presentations and tested on 2014J:

 # Method and Idea 

 1. Baseline : the student's own earlier late rate.
 2. Logistic regression : earlier late rate, average score, days late, number of TMAs, deprivation, disability, education. 

Results on 2014J (data the model never saw):

1. AUC (higher is better): baseline 0.650, logistic regression 0.699.
2. Accuracy at 0.5: baseline 0.814, logistic regression 0.824.
3. Brier score (lower is better): baseline 0.157, logistic regression 0.132.

the logic regression won on all three measueres but the gain is moderate.

The risk for every student in a running course is saved in `PREDICTIONS` (587 HIGH, 438 MEDIUM, 4,462 LOW) and used by the system: `lecturer_pkg.at_risk_students` warns a lecturer which of their students are at risk before the next deadline (e.g. 228 HIGH-risk students in CCC-2014J).

![Prediction](screenshots/12_prediction_1.png)
![Prediction](screenshots/12_prediction_2.png)
![At-risk students](screenshots/13_at_risk.png)

## 11. Ask your system (AI)

A local, free model (Ollama, `llama3.2:1b`) answers questions in normal words, using only data selected from the project's views.

  # Brief rule  How it is enforced 

1. Reads only from views: every query is checked to be a SELECT on a `v_` view, and the AI never gets a database connection.

2. Never changes data: requests to change data are refused before the AI is called, and only SELECT statements are run.

3. Never invents information: if no view matches the question, the AI is not asked; comparisons are computed in SQL; and the source data is printed under every answer.

Testing: the first version gave wrong answers (numbers from the wrong table, "No" for the deprivation question, an invented weather report and an invented student). Each was fixed: one view per question, values sent as `name = value`, comparisons as SQL-computed fact sentences, and guards for data changes, personal data and questions with no matching view.

![Ask your system](screenshots/14_ai_1.png)
![Ask your system](screenshots/14_ai_2.png)

## 12. Demo video

## 13. Website (extra)

The website code is in [app.py](app.py) (theme in [.streamlit/config.toml](.streamlit/config.toml)).
It runs locally at http://localhost:8501 because the Oracle database is on my laptop.

Watch it working in the demo video: [DeadlineRescue demo](PASTE-YOUR-VIDEO-LINK-HERE) (from 3:35).

How to run it:

1. Install once: python -m pip install streamlit oracledb
2. In the finalproject folder: python -m streamlit run app.py
3. type in powershell cd C:\Users\hp\PLSQL_2026_2027_1_E\finalproject
python -m streamlit run app.py, you will be redirected to the website in your browser then enter the database password, then a username (STU_24734, LEC_AAA, ADMIN1).

![Website - lecturer dashboard](screenshots/15_website_1.png)

![Website - student dashboard](screenshots/15_website_2.png)

link to the demo videos :https://drive.google.com/drive/folders/14tCgyYiLJUc0_JxVfaq7vSarqPTAsXlL?usp=sharing