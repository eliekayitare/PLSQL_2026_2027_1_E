# Assignment 4: The AUCA Registrar Module

INSY 8311 Database Development with PL/SQL
Nicolas Kavumbagu | ID: 28289 (individual work)

## How the module is organised

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG`, `REGISTRAR_LOG_SEQ`, three baseline SQL queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` and a SELECT that calls them |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` |
| `05_registration_day_test.sql` | 4 | Registration Day test, ends with `ROLLBACK` |

The scripts run in the order of their numbers. Functions only read data; all INSERT/UPDATE statements are in procedures. No function or procedure issues COMMIT or ROLLBACK (R9): only the test scripts do.

## Design decisions

* **Why `fn_can_enroll` returns VARCHAR2 and not BOOLEAN.** A BOOLEAN only says yes or no, but the Registrar needs the reason, and the same text is used in the log and in the `Rejected: [reason]` message. Also, BOOLEAN is a PL/SQL type and not an SQL type in Oracle 21c XE: if a function returning BOOLEAN is used in a SELECT statement, Oracle refuses it with `ORA-06552: PL/SQL: Statement ignored` and `ORA-06553: PLS-382: expression is of wrong type`. A VARCHAR2 function can be used in SQL.
* **Reuse.** The seat count is only in `fn_seats_left`, the letter grade only in `fn_letter_grade`, the log INSERT only in `pr_log_action`, and the GPA rule only in `pr_recalculate_gpa`.
* **"Graded" means the enrollment has a score** (`score IS NOT NULL`), everywhere.
* **`pr_record_score`.** The old score is read with an aggregate query (`MAX`), which always returns one row, so an unknown enrollment gives NULL and no exception. The UPDATE then uses `SQL%ROWCOUNT = 0` to detect an enrollment that does not exist. The 0-100 check comes first.
* **Default parameter.** In `pr_recalculate_all_gpas` the OUT parameters come after `p_min_graded`, so calling it with the default needs named notation for the other two parameters.
* **Report letters.** `pr_course_report` counts the letters with `fn_letter_grade(score)` (R6). In the existing data 13 stored grades do not follow R6 (for example enrollment 418: score 79.5, grade 'B').

## Phase 3 compared with the Phase 0 GPA check

The Phase 0 GPA check (stored GPA differs from the R7 GPA by more than 0.5) returns **1 student** (1110: stored 3.00, R7 3.62).

| Call | Students processed | Changed | Unchanged |
|---|---|---|---|
| `pr_recalculate_all_gpas` (default, `p_min_graded` = 1) | 47 | 47 | 0 |
| `pr_recalculate_all_gpas(p_min_graded => 3)` | 5 | 5 | 0 |

The check only lists differences above 0.5, but the procedure updates every difference, so it changes 47 GPAs. With `p_min_graded => 3` only the 5 students with at least three graded courses are processed. Students 1070, 1076 and 1100 have no enrollment and are skipped in both calls. Each call is followed by ROLLBACK in the test, so the stored GPAs stay as they were.

## Lessons learned

* A function used in SQL must not change data, so all writes belong to procedures.
* The order of the checks in `fn_can_enroll` is part of the result: the first rule that fails is the one returned.
* When the caller owns COMMIT and ROLLBACK, a test can be repeated with the same results.
* An OUT parameter placed after a parameter with a default value forces named notation.

## Challenges

* The IDs in the brief (students 1001-1050, courses 101-115) are not the IDs in my database (students 1061-1110, courses 121-135, 70 enrollments). I used the brief's IDs and the module's not-found rules; the differences are explained in the PDF report.
* Formatting a score for the message: `Score saved: 91 (A)` needed the trailing "." of the number format removed.
* Existing grades that do not follow R6 (see above).
