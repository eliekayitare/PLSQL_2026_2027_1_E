# Assignment 4 - The AUCA Registrar Module

Author: Keza Edwina | ID: 28073

## How the module is organised

| Script | Phase | Content |
| --- | --- | --- |
| 01_setup_and_baseline.sql | 0 | REGISTRAR_LOG table, REGISTRAR_LOG_SEQ, three baseline SQL queries |
| 02_functions.sql | 1 | fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, fn_can_enroll, plus one SELECT calling all five |
| 03_procedures.sql | 2 | pr_log_action, pr_round_score (with test block), pr_enroll_student, pr_record_score, pr_recalculate_gpa |
| 04_batch_and_reports.sql | 3 | pr_recalculate_all_gpas, pr_course_report, and their test calls |
| 05_registration_day_test.sql | 4 | Registration Day test, ends with ROLLBACK |

Run the scripts in the order of their numbers. Dependencies between objects:

- fn_can_enroll calls fn_seats_left.
- pr_enroll_student calls fn_can_enroll, fn_student_name and pr_log_action.
- pr_record_score calls pr_round_score, fn_letter_grade and pr_log_action.
- pr_recalculate_gpa calls fn_student_average and pr_log_action.
- pr_recalculate_all_gpas calls pr_recalculate_gpa.
- pr_course_report calls fn_seats_left.

## Design decisions

- **fn_can_enroll returns VARCHAR2, not BOOLEAN.** BOOLEAN exists only in PL/SQL; the SQL engine has no BOOLEAN data type. A function returning BOOLEAN can be called from PL/SQL, but calling it in a SELECT (for example `SELECT fn_can_enroll_bool(1010, 103) FROM dual`) fails with an error (such as ORA-06553 / PLS-382 or ORA-00902) because SQL cannot handle the returned type. A VARCHAR2 result also tells the caller which rule failed, not only that one failed.
- **Functions never change data**, so they can be used inside SELECT statements. All INSERT/UPDATE work is done by procedures.
- **No COMMIT or ROLLBACK in any function or procedure (R9).** The calling program decides. This is why the test calls in 04 and the whole of 05 finish with ROLLBACK.
- **All logging goes through pr_log_action (R8)**; the other procedures never insert into REGISTRAR_LOG directly.
- **Grade distribution in pr_course_report** counts the stored grade (written by pr_record_score through fn_letter_grade), so the R6 thresholds exist in one place only.
- **pr_record_score reads the old score before updating**, so that the log can show the old and new score, and uses SQL%ROWCOUNT to detect an enrollment ID that does not exist.
- **Test 05 counts only this run's log rows** by remembering the last log_id before the test starts.

## Phase 3 comparison with the Phase 0 GPA check

The Phase 0 GPA check lists the students whose stored GPA differs from the R7 GPA by more than 0.5 (for example student 1050, stored 3.00 against 3.62 by R7). pr_recalculate_all_gpas with the default (p_min_graded = 1) changed 50 GPAs and left 0 unchanged, so every Active student's stored GPA differed from the R7 value, not only the ones with a gap above 0.5. With p_min_graded => 3 it changed 6 GPAs and left 0 unchanged, because only 6 Active students have at least three graded courses.

## Lessons learned

- **Reuse beats repetition.** Each rule is written in one place only: the grade thresholds (R6) live in fn_letter_grade, the capacity check (R3) in fn_seats_left, and all logging (R8) in pr_log_action. Because the other objects call them, a change to a rule is made once and every object follows.
- **Functions and procedures have different jobs.** Functions only read data, so they can be used inside a SELECT (shown in Phase 1). Procedures change data and report back through OUT parameters.
- **The caller controls the transaction (R9).** Since no object commits or rolls back, the Registration Day test can run many changes and then undo all of them with one ROLLBACK, and it can be run again with the same results.
- **Choose the return type for the caller.** A VARCHAR2 result carries the exact reason a rule failed and works in SQL, which a BOOLEAN cannot.
- **Parameter modes matter.** pr_round_score uses IN OUT, pr_enroll_student and pr_record_score use OUT for their message, and pr_recalculate_gpa returns two values through OUT parameters.
- **%TYPE keeps code tied to the tables.** Parameters and variables follow the column definitions instead of repeating data types.

## Challenges faced

- **NULL values in the CASE statement of pr_course_report.** A PL/SQL CASE statement without an ELSE raises CASE_NOT_FOUND when nothing matches. Ungraded enrollments have a NULL grade, so the CASE needed an `ELSE NULL` branch.
- **Logging a rejected score for an enrollment that does not exist.** pr_record_score must use SQL%ROWCOUNT to detect a missing enrollment, but the log also needs the student, the course and the old score. The solution was to read those values first in a small block that ignores NO_DATA_FOUND, then update and check SQL%ROWCOUNT.
- **Repeatable tests.** The batch procedure changes the GPA of every student. Without a ROLLBACK after each call in script 04, the second call (p_min_graded => 3) would have started from the data changed by the first, and script 05 would not have shown the GPA of student 1001 going from 3.80 to 3.57. Each call is therefore followed by a ROLLBACK.
- **Calling a procedure that has a default parameter followed by OUT parameters.** p_min_graded has a default but p_changed and p_unchanged do not, so the call that uses the default has to pass the OUT parameters with named notation.
- **Formatting numbers in messages.** Joining a NUMBER to text gives '.5' for 0.5 and, with a fixed format, '91.0' for 91. TO_CHAR with the FM format plus TRIM was used so that the message reads 'Score saved: 91 (A)' and 'Score saved: 87.5 (B)'.
- **Counting only this run's log rows.** The Registration Day script remembers the last log_id before the test starts, so that Step 6 and Step 7 count only the rows created by the test.
