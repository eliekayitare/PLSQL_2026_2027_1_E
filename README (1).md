# Project 4: AUCA Registrar Module

**Student:** BARAHIRA SHIMWA ORGAN | **ID:** 28993 | **Course:** INSY 8311 PL/SQL
**Branch:** `28993_barahira_shimwa_organ_project4`
**Database:** Oracle XE 21c (Docker), XEPDB1, user `LECTURER`, tool: SQL Developer 24.3

## 1. How the module is organised

| File | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table (CHECK on `action`), `REGISTRAR_LOG_SEQ`, `ENROLLMENT_SEQ` if missing, 3 baseline queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, plus SELECTs that call them |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas` (cursor FOR loop), `pr_course_report` (outer cursor + inner cursor with a parameter) |
| `05_registration_day_test.sql` | 4 | One transaction, steps 1 to 7, ends with `ROLLBACK` |

The scripts run in the order of their numbers. Objects depend on each other like this:
`fn_seats_left` → `fn_can_enroll` → `pr_enroll_student`;
`fn_letter_grade` + `pr_round_score` → `pr_record_score`;
`fn_student_average` → `pr_recalculate_gpa` → `pr_recalculate_all_gpas`.
Every procedure that changes something writes its log row through `pr_log_action`, so the logging code exists only once.

## 2. My dataset
The official lab script was not available to me, so I built my own dataset (50 students, 15 courses, 75 enrollments) with the same tables and columns.
Because of that, some situations that the Registration Day test needs did not exist: a 500-level course, a student with a GPA below 3.0, a course that is already full, and the exact scores that give the GPAs in T12 and T13.

I ran one extra script, `optional_align_test_data.sql`, once, before the second test run. It changes only these rows:
- course 110 gets the code `CS501` (so it is a 500-level course);
- student 1016 gets GPA 2.96;
- enrollments 16, 51 and 62 are moved to course 115 (so it has 3 Active enrollments; the table still has 75 rows);
- students 1001 and 1010 get stored GPAs of 3.80 and 2.80, and enrollments 1, 2, 4, 19, 20 and 21 get new scores.

This script is not one of the five numbered scripts, and the module code does not depend on it.

## 3. Design decisions
- **`fn_can_enroll` returns VARCHAR2, not BOOLEAN.** The caller must know *which* rule failed. The returned text is reused in the log (`details`) and in the message `Rejected: ...`; a BOOLEAN could only say yes or no. Also, BOOLEAN exists only in PL/SQL. Oracle 21c has no BOOLEAN type in SQL, so a function that returns BOOLEAN cannot be used in a SELECT statement, and VARCHAR2 can. When I created a throw-away function that returns BOOLEAN and ran `SELECT fn_test_bool FROM dual`, I got: `ORA-00902: invalid datatype` (SQL cannot accept a BOOLEAN returned by a function).
- **R9, no COMMIT or ROLLBACK inside functions or procedures.** The calling block decides. In `04` the demo block rolls back its GPA changes so the data stays as it was for the Phase 4 test. `05` ends with `ROLLBACK`, so it can be run again and gives the same results.
- **Functions never change data**, so they can be called inside SELECT statements.
- **"Already enrolled"** counts any enrollment row for the same student and course, whatever its status, because the table has `UNIQUE(student_id, course_id)`; a second row would fail anyway.
- **`pr_record_score`** copies the score into a local variable, because `p_score` is IN only and `pr_round_score` needs an IN OUT variable. It uses `SQL%ROWCOUNT = 0` to detect an enrollment ID that does not exist. A NULL score is rejected like an out-of-range score.
- **Number format:** `RTRIM(TO_CHAR(x,'FM990.9'),'.')`, so 91 prints as `91` and 87.5 as `87.5`, as in the expected messages.
- **CHECK constraint:** the brief writes `'SCORE_REJECTED '` with a space at the end. I assumed this is a typo and used `'SCORE_REJECTED'`.
- **`ENROLLMENT_SEQ`** is created in script 01 only if it does not exist yet, starting after the highest enrollment ID. My dataset did not have it.
- **`fn_seats_left`** counts Active enrollments only (R3), and returns NULL for an unknown course, so `fn_can_enroll` can tell the two cases apart.
- **No hard-coded values:** the enrollment ID in the test is found with a SELECT, and the 500-level rule reads the first digit from the course code.

## 4. Baseline and module results
- **Baseline queries (script 01):** the three result tables are in the PDF report (capacity overview, GPA check, students waiting for grades).
- **`pr_recalculate_all_gpas` with the default (`p_min_graded = 1`):** changed = **36**, unchanged = **1**.
- **Same procedure with named notation (`p_min_graded => 3`):** changed = **4**, unchanged = **0**.
- **Comparison with the Phase 0 GPA check:** the GPA check lists only students whose stored GPA differs from the rule R7 GPA by more than 0.5, and it showed 17 students. The procedure changes a GPA when it differs *at all*, so far more students are counted (36). The stored GPAs in my own dataset were not calculated from the scores, so most of them were different from the R7 value, usually by a small amount. The students with at least three graded courses (4 of them) were all changed as well.
- Both demo calls were rolled back, so the baseline data was not changed.

## 5. Test results (T1 to T15)
The table with the actual results is in the PDF report. All 15 results match the expected results, after the data change described in section 2.

I ran the Registration Day script twice:
1. **First run (my original data):** T3 and T5 were accepted instead of rejected, T12 gave 3.80 → 3.35 and T13 gave 3.72 → 3.44. The log showed ENROLL 3 and ENROLL_REJECTED 4. The code was behaving correctly; the data did not contain the situations the test needs.
2. **Second run (after `optional_align_test_data.sql`):** all results match: ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2, and after the ROLLBACK 75 enrollments and 0 log rows.

The enrollment number in T8 is different in the two runs (79, then 82). This is normal: `ROLLBACK` undoes the inserted rows but does not move a sequence back.
All 12 functions and procedures show as VALID in `USER_OBJECTS`, and `USER_ERRORS` is empty.

## 6. Challenges and lessons learned
**Challenges**
- Getting Oracle XE to run on Debian took a long time. I used Docker, and the first install failed on a missing package (a 404 error), which I solved by changing the apt mirror and repairing the install. Then I had to learn how to connect SQL Developer to `XEPDB1`.
- The official lab data was missing, so I built my own dataset. My first test run then showed me that the expected results of the test depend on specific data (a 500-level course, a full course, certain GPAs), so I had to adjust some rows and document it.
- At first I could not see the `DBMS_OUTPUT` text. With *Run Script* (F5) it appears in the **Script Output** tab, not in the DBMS Output pane.
- The demo in script 04 changes GPAs. If I had kept those changes, the T12 and T13 results in script 05 would have been different, so the demo block rolls them back.

**Lessons**
- A function that is used inside SQL must not change data, and returning text is more useful than returning BOOLEAN.
- OUT parameters need a variable in the calling block; IN OUT parameters send a value in and give a new value back (`pr_round_score`).
- Reusing small objects (`fn_seats_left`, `pr_log_action`, `fn_letter_grade`) keeps each rule in one place.
- Because of `ROLLBACK`, a test can be repeated and always starts from the same data; sequences are the exception, since they keep counting.
- After each `CREATE OR REPLACE`, check `USER_ERRORS` and `USER_OBJECTS` instead of assuming it compiled.
