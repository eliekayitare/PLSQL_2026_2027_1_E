# AUCA Registrar Module (Assignment 4)

**Author:** Munyemana Umuhoza Delice Christella | **ID:** 28208
**Branch:** `28208_munyemana_umuhoza_delice_christella_assignment4`

## What this project is about

The Registrar's Office at AUCA used to manage enrollments and grades by running `UPDATE` and `INSERT` statements by hand. That caused real problems: a student was enrolled twice in the same course, a course was filled beyond its capacity, a score of 105 was saved, and nobody could say who had changed a student's GPA or when.

My job was to build the **Registrar Module** in Oracle. Staff no longer touch the tables directly. They call my functions and procedures, which apply the university's rules every single time and write every change into a log table (`REGISTRAR_LOG`).

## The rules the module enforces

| Rule | What it says | Where it is applied |
|---|---|---|
| R1 | Only students with status 'Active' may enroll | `fn_can_enroll` |
| R2 | A student cannot be enrolled twice in the same course | `fn_can_enroll` |
| R3 | Active enrollments cannot go above `max_students` | `fn_seats_left`, `fn_can_enroll` |
| R4 | 500-level courses need a GPA of at least 3.0 | `fn_can_enroll` |
| R5 | Scores are between 0 and 100 and rounded to the nearest 0.5 | `pr_round_score`, `pr_record_score` |
| R6 | Letter grades: 90+ A, 80+ B, 70+ C, 60+ D, below 60 F | `fn_letter_grade` |
| R7 | GPA = average of graded scores / 25, 2 decimals, max 4.00 | `fn_student_average`, `pr_recalculate_gpa` |
| R8 | Every enrollment, rejected enrollment, score change and GPA change is logged with `USER` and `SYSDATE` | `pr_log_action` |
| R9 | Functions and procedures never `COMMIT` or `ROLLBACK` | all objects |

## How the project is organised

Everything lives in the `Assignment4` folder. The scripts must be run **in the order of their numbers**, because each one needs the one before it.

```
Assignment4/
  01_setup_and_baseline.sql      Phase 0: log table, sequence, 3 baseline queries
  02_functions.sql               Phase 1: 5 helper functions
  03_procedures.sql              Phase 2: 5 core procedures
  04_batch_and_reports.sql       Phase 3: batch GPA update and course report (cursors)
  05_registration_day_test.sql   Phase 4: Registration Day integration test
  README.md                      this file
  28208_munyemana_umuhoza_delice_christella_assignment4.pdf   the report
```

### Phase 0: setup and baseline (`01_setup_and_baseline.sql`)
- Creates the `REGISTRAR_LOG` table (with a CHECK constraint that only allows `ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED` and `GPA_UPDATE`) and the sequence `REGISTRAR_LOG_SEQ`.
- Runs three plain SQL queries to take a snapshot of the data before the module changes anything: a capacity overview, a GPA check and a "waiting for grades" list.

### Phase 1: helper functions (`02_functions.sql`)
None of these change data, so they can all be used inside a `SELECT`.

| Function | What it does |
|---|---|
| `fn_letter_grade(p_score)` | Turns a score into A to F (R6). Returns NULL for a NULL score. |
| `fn_student_name(p_student_id)` | First and last name, or `'Unknown student'`. |
| `fn_seats_left(p_course_id)` | `max_students` minus Active enrollments, or NULL if the course does not exist (R3). |
| `fn_student_average(p_student_id)` | Average of the graded scores (2 decimals), or NULL if nothing is graded. |
| `fn_can_enroll(p_student_id, p_course_id)` | Returns `'OK'` or the first rule that fails (R1 to R4). |

### Phase 2: core procedures (`03_procedures.sql`)

| Procedure | What it does |
|---|---|
| `pr_log_action` | Writes one row into `REGISTRAR_LOG` (R8). Every other procedure uses it. |
| `pr_round_score` | Rounds the score it receives to the nearest 0.5 and hands it back in the same `IN OUT` parameter (R5). |
| `pr_enroll_student` | Calls `fn_can_enroll`. If the answer is `'OK'` it inserts the enrollment and logs `ENROLL`, otherwise it inserts nothing and logs `ENROLL_REJECTED`. Returns a message in an `OUT` parameter. |
| `pr_record_score` | Checks the score is between 0 and 100, rounds it, saves the score and the letter grade, and logs `SCORE` or `SCORE_REJECTED`. |
| `pr_recalculate_gpa` | Recalculates a student's GPA with `fn_student_average` (R7), updates `STUDENTS` if it changed, and logs `GPA_UPDATE`. |

### Phase 3: batch processing and reports (`04_batch_and_reports.sql`)
- `pr_recalculate_all_gpas` loops over all Active students with a cursor `FOR` loop and calls `pr_recalculate_gpa` for each student who has enough graded courses. It counts how many GPAs changed and how many stayed the same.
- `pr_course_report` prints a report for each course using an explicit outer cursor (`OPEN`, `FETCH`, `CLOSE`) and an inner cursor with a parameter. It shows the instructor, seats left, number graded, average score and how many A, B, C, D and F there are, and ends with a department total.

### Phase 4: Registration Day test (`05_registration_day_test.sql`)
One anonymous block that simulates a busy registration day in a **single transaction**: it sets up the test conditions, processes seven enrollment requests, records four scores, recalculates two GPAs, prints the Computer Science report, checks the log and the object status, and finishes with a `ROLLBACK`. Because of the rollback, it can be run again and again with the same results.

## Design decisions (and why I made them)

**1. `fn_can_enroll` returns `VARCHAR2`, not `BOOLEAN`.**
There are two reasons.
- A `BOOLEAN` can only say yes or no. The Registrar needs to know **why** an enrollment fails ('STUDENT NOT ACTIVE', 'COURSE FULL', 'GPA TOO LOW' and so on), and a text result carries that reason. `pr_enroll_student` also puts the same reason in the log and in the message.
- A `BOOLEAN` function can't be used in SQL. In the Oracle version we use in the lab, `BOOLEAN` exists in PL/SQL but not as a SQL data type. If I tried something like `SELECT fn_can_enroll_boolean(1010, 103) FROM dual;`, Oracle would refuse it with an error along the lines of `ORA-06552 / PLS-00382: expression is of wrong type`. With `VARCHAR2` I can call `fn_can_enroll` straight from a `SELECT` and even test every student against every course in one query.

**2. Functions never change data, and nothing commits (R9).**
Functions only read. Procedures change data but never `COMMIT` or `ROLLBACK`. The program that calls them decides whether to keep or undo the work. That is exactly why the Registration Day test can finish with a `ROLLBACK` and leave the database untouched.

**3. One place for logging.**
Only `pr_log_action` inserts into `REGISTRAR_LOG`. Every other procedure calls it, so the log format and the sequence are handled in one place, not copied around.

**4. Reuse, no repeated logic.**
`fn_can_enroll` calls `fn_seats_left` for the capacity check. `pr_record_score` uses `pr_round_score` and `fn_letter_grade`. `pr_recalculate_gpa` uses `fn_student_average`. `pr_course_report` uses `fn_seats_left` and `fn_letter_grade`. If a rule changes, I only need to change it in one place.

**5. `fn_can_enroll` checks in a fixed order.**
Student not found, student not active, course not found, already enrolled, course full, GPA too low. It stops at the first problem, so the answer is always the first rule that fails.

**6. "Already enrolled" looks at any enrollment row.**
I count any existing enrollment for that student and course, not only Active ones, because a second row for the same pair would clash with the "no double enrollment" rule.

**7. The 500-level rule is derived, not hardcoded.**
I take the first digit of the course code with `REGEXP_SUBSTR`, so any course such as CS501 is detected automatically. Values like the minimum GPA (3.0), the 'Active' status and the divisor 25 are kept as named constants at the top of each object.

**8. `%TYPE` for column values.**
Parameters and variables that hold a column value use `%TYPE` (for example `p_student_id IN students.student_id%TYPE`), so they follow the column if its type changes.

**9. `SQL%ROWCOUNT` is saved right away.**
In `pr_record_score` I copy `SQL%ROWCOUNT` into a variable immediately after the `UPDATE`, because the next statement (the log call) would reset it.

**10. Messages come back through `OUT` parameters.**
The procedures report problems through `OUT` parameters and messages, as the assignment asked, not with custom exceptions. I only use basic handlers (`NO_DATA_FOUND`, `DUP_VAL_ON_INDEX`).

**11. A score message without a trailing ".0".**
The expected message for 91.2 is `Score saved: 91 (A)`, so the message prints whole numbers without decimals and half points with one decimal (`87.5`).

**12. Safe to re-run.**
Script 01 drops the log table and sequence first (ignoring "does not exist" errors), and every function and procedure is created with `CREATE OR REPLACE`.

## Results

### Phase 0 baseline (before the module)
- **Capacity overview:** 15 courses. CS202 is the fullest at 36% and PSY101 the emptiest at 4.4%. The Active enrollments add up to 70.
- **GPA check (difference greater than 0.5):** one student, 1050, with a stored GPA of 3.00 where rule R7 gives 3.62.
- **Waiting for grades:** four students (1001, 1003, 1007 and 1009), one ungraded course each.

### Phase 3: batch GPA update compared with the Phase 0 GPA check
I called `pr_recalculate_all_gpas` twice, rolling back after each call so both started from the same data:

| Call | Result |
|---|---|
| Default (`p_min_graded` = 1) | changed: **[47]**, unchanged: **[0]** |
| Named notation (`p_min_graded => 3`) | changed: **[5]**, unchanged: **[0]** |

How this compares with Phase 0:
- The Phase 0 check only listed students whose stored GPA was off by **more than 0.5**, and it found one: student 1050 (3.00 stored, 3.62 expected). The batch procedure updates **any** GPA that is different, even by a small amount, so its "changed" number can be bigger than the Phase 0 list. Student 1050 is one of the students it fixes.
- With `p_min_graded => 3`, only students with at least three graded courses are looked at, so fewer students are processed and the two counts are smaller than in the default call.

### Phase 4: Registration Day
Tests T1 to T12 and T14 gave the expected results. Two results differ from the assignment's table, and I explained both in the report:

- **T13 (GPA of student 1010):** expected 2.80 -> 3.05, I got 2.80 -> 3.50. In my database student 1010 has no other enrollments, so the new score of 87.5 is their only graded score. By rule R7 that gives 87.5 / 25 = 3.50, so the procedure calculated it correctly. The expected 3.05 assumes more graded enrollments than my data has.
- **T15 (after the rollback):** expected 75 enrollments, I got 70. My database had 70 enrollments before the test (the Phase 0 overview shows the same total), and it was back at 70 after the `ROLLBACK`, with no test rows left in the log. The script prints the count before and after, so it works with whatever number the database really has.

All 12 functions and procedures show as `VALID` in `USER_OBJECTS`.

## Lessons I learned

- **A `ROLLBACK` is only as safe as the transaction around it.** Running a `CREATE OR REPLACE` statement makes Oracle commit everything that was still waiting. Early on, I recompiled a procedure while some test rows were still uncommitted, and they were saved by accident. Now I always `ROLLBACK` before recompiling anything.
- **Sequences do not roll back.** After a rollback the log IDs keep counting up (for example they started at 245, not 1). That is normal, so the test counts the rows of "this run" using the last `log_id` from before the test, not by assuming the log starts empty.
- **Small details matter.** `91.0` and `91` look almost the same, but they are different messages. Reading the expected output carefully saved me from a failing test.
- **Letting functions reuse each other pays off.** Because every rule lives in one place, fixing or checking something took minutes, not an hour of searching.
- **Test with the real data, not the data I imagine.** My database had 70 enrollments and not 75, and student 1010 had no other grades. I learned to check the data first and then explain differences honestly, instead of changing the data to force a match.
- **Functions callable from SQL are powerful.** Being able to write `SELECT course_code, fn_seats_left(course_id) FROM courses` made testing and reporting much easier.

## Challenges I faced

- **Not knowing the exact column names at first.** I checked the table structure and made sure every query and `%TYPE` matched the real columns before building on them.
- **The accidental commit** described above. I had to work out from the log which rows had been saved (two extra enrollments, a changed score and a changed GPA) and restore them by hand.
- **Differences between my data and the expected results** (T13 and T15). I had to understand why they happened and explain them clearly, since the code was correct.
- **A SQL error in the Phase 4 loop.** An `ORDER BY` placed straight after a list of `UNION ALL` selects was not accepted inside the PL/SQL loop. Wrapping the list in a subquery fixed it.
- **Running only part of the Phase 4 block** gave a confusing "end-of-file" error. The block has to be run as a whole, from `DECLARE` to the final `/`.
- **Following the Git rules exactly:** working on my own branch of the class repository, committing phase by phase, and never pushing to `main`.

## How to run it

On a freshly installed lab database, run the scripts in this order (in SQL Developer, use **Run Script / F5**):

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

Turn on `SET SERVEROUTPUT ON` to see the printed messages. The Phase 4 script ends with a `ROLLBACK`, so it can be run as many times as you like.