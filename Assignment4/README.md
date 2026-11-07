# The AUCA Registrar Module (Assignment 4)

**Student:** Hornella Murerwa | **ID:** 28229
**Course:** INSY 8311 Database Development with PL/SQL
**Branch:** `28229_hornella_murerwa_assignment4`
**Database:** Oracle Database 21c XE, pluggable database `XEPDB1`, user `lecturer`, run from SQL Developer 26.2

## What this project is

This is a small registrar module written in PL/SQL on top of the class tables (`students`, `courses`, `enrollments`). It can decide whether a student is allowed to enroll in a course, enroll them, record and grade a score, recalculate GPAs, and print a report per course. Every action that matters is written to a new table, `registrar_log`, so there is a trail of what happened.

I built it in five phases, and each phase has its own script. I tested every object as soon as I created it, before moving on to the next one, because the later objects call the earlier ones.

## How it is organised

| File | Phase | What is in it |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `registrar_log` table and sequence, plus three SQL queries that take a snapshot of the data before I changed anything |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, and a SELECT that calls all five |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas` (cursor FOR loop) and `pr_course_report` (outer and inner cursors) |
| `05_registration_day_test.sql` | 4 | The Registration Day integration test, T1 to T15 |
| `28229_hornella_murerwa_assignment4.pdf` | | The report: code of every object, a screenshot of every test output, and the completed test table |

The objects depend on each other in this order: `pr_log_action` is used by the other procedures, `fn_seats_left` is used by `fn_can_enroll`, `fn_can_enroll` is used by `pr_enroll_student`, `fn_student_average` is used by `pr_recalculate_gpa`, and `pr_recalculate_gpa` is used by `pr_recalculate_all_gpas`. That is why the scripts have to run in number order.

## How to run it

1. Connect to `XEPDB1` as `lecturer` (host `localhost`, port 1521, service name `XEPDB1`).
2. Run the scripts with **Run Script (F5)** in the order `01`, `02`, `03`, `04`, `05`.
3. The scripts expect the class data in its original state: **75 enrollments** and an empty `registrar_log`. Script `01` creates the log table fresh each time (it drops the old one first if it exists), so it is safe to re-run.
4. `05_registration_day_test.sql` is a series of six blocks (A to F). It can be run all at once, or one block at a time as long as all six run in the same session. It makes real changes and undoes them with `ROLLBACK` at the end, so the data is the same afterwards. No script or procedure ever issues a `COMMIT`.

## Design decisions

**Why `fn_can_enroll` returns VARCHAR2 and not BOOLEAN.** In Oracle 21c the SQL language has no BOOLEAN type. BOOLEAN exists only inside PL/SQL. A function that returns BOOLEAN can be used in PL/SQL code, but not inside a SELECT statement, because SQL has no way to display or carry that value. A VARCHAR2 can be used everywhere, so I can run `SELECT fn_can_enroll(1010, 103) FROM dual` and test it directly, which is exactly what I did in Phase 1. It also carries more information: instead of only "no", it says *which* rule failed (`GPA TOO LOW`, `COURSE FULL`, and so on). That lets `pr_enroll_student` write the reason into the log and into its message without running any check a second time.

I tried this myself with a tiny test function, `fn_test_bool`, that just returns `TRUE`. The function compiled without any problem (`Function FN_TEST_BOOL compiled`), because PL/SQL accepts BOOLEAN. But `SELECT fn_test_bool FROM dual;` failed with **ORA-00902: invalid datatype**. So the problem is not the function. It is that a SELECT is SQL, and SQL cannot work with a BOOLEAN value. I dropped the test function afterwards, so it is not part of the module.

**`fn_can_enroll` checks the rules in a fixed order.** It stops at the first rule that fails, in the order the assignment gives: student exists, student is Active, course exists, not already enrolled, seats left, then the GPA rule for 500-level courses. The order matters. For example, suspended student 1049 asking for course 104 must be rejected as `STUDENT NOT ACTIVE`, even though they are also already enrolled in that course. For "already enrolled" I count any existing row for the student and course, whatever its status, because the table has a unique constraint on that pair.

**No repeated logic.** The seat count lives only in `fn_seats_left`, and `fn_can_enroll` calls it. All the enrollment rules live only in `fn_can_enroll`, and `pr_enroll_student` just calls it and acts on the answer. If a rule changes, it changes in one place.

**The log fills in its own details.** `logged_by` and `logged_at` have column defaults (`USER` and `SYSDATE`), so `pr_log_action` does not have to supply them. A CHECK constraint on `action` only allows the five valid action names, so a typo cannot create a bad log row.

**Rounding and grading.** `pr_round_score` has an IN OUT parameter and rounds with `ROUND(score * 2) / 2`, which gives the nearest 0.5 (87.3 becomes 87.5). `pr_record_score` checks the range 0 to 100 first, then rounds, then asks `fn_letter_grade` for the grade, so the score and the grade are always stored together.

**`SQL%ROWCOUNT` for a missing enrollment.** In `pr_record_score`, I decide that an enrollment does not exist by checking `SQL%ROWCOUNT = 0` right after the UPDATE. I also read the student, course and old score before the update, but only so the log row has useful details. The "not found" decision itself comes from the UPDATE.

**GPA only changes when it needs to.** `pr_recalculate_gpa` writes to the table and to the log only when the new GPA really differs from the old one. If a student has no graded scores, the GPA is left alone and the current value is returned. For an unknown student both OUT values come back NULL.

**Procedures never commit.** None of the procedures use `COMMIT` or `ROLLBACK`. The calling program decides whether to keep or undo the work. That is what lets my test script undo everything with one `ROLLBACK`.

**The report uses two cursors.** `pr_course_report` has an explicit outer cursor (OPEN, FETCH, CLOSE) over the courses, and an inner cursor with a parameter over each course's enrollments. The grade distribution is counted with a CASE in the inner loop. The department average is the total of all scores divided by the number of graded enrollments, not an average of the course averages, so large courses count for more.

## How I tested it

I tested each object right after creating it, using a small block that printed the results with `DBMS_OUTPUT`, and I rolled the data back after each test so the next one started from the same state. I compared every result with what I expected from the data before I moved on.

- **Phase 0 baseline.** The capacity overview put CS202 at the top (10 of 25 seats, 40%) and PSY101 at the bottom (6.7%). The GPA check found one student whose stored GPA was more than 0.5 away from what rule R7 gives: student 1050 (stored 3.00, calculated 3.62). Four students were waiting for grades: 1001, 1003, 1007 and 1009, one course each.
- **Phase 1.** I called each function on known values, for example `fn_letter_grade(59.5)` gave F and `fn_seats_left(115)` gave 32. A single SELECT then called all five functions on real rows.
- **Phase 2.** For each procedure I ran several cases (accepted and rejected) and checked the rows, the messages and the log, then rolled back.
- **Phase 3.** `pr_recalculate_all_gpas` processed all 50 students by default and changed 50 GPAs, and with `p_min_graded => 3` it processed 6 students and changed 6. These numbers are bigger than the single mismatch in my Phase 0 check because the two measure different things. The Phase 0 check only listed students whose stored GPA was more than 0.5 away from the R7 value, while the batch counts any difference, even 0.01. Most of the stored GPAs in the class data are close to, but not exactly, the average score divided by 25.
- **Phase 4.** The Registration Day script ran all 15 checks, and every actual result matched the expected one: T1 enrolled Jack Anderson in CS202, T2 to T7 were rejected for the right reasons, T8 and T9 saved 87.5 (B) and 91 (A), T10 and T11 were rejected, T12 gave 3.80 to 3.57 and T13 gave 2.80 to 3.05. The log held ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2 and GPA_UPDATE 2, and after the ROLLBACK there were 75 enrollments and no test rows in the log.

## Challenges I ran into

- **My starting data was not the original data.** In Assignment 1 I had deleted five enrollments (grade C, score below 73), so the table had 70 rows instead of 75. The Phase 4 expectations (T12 and T13) depend on those rows, so before starting I restored the five rows from my Assignment 1 output and checked the count was 75 again.
- **A compile error in the test script.** My first version of the Step 2 loop used `ORDER BY` after a `UNION ALL` directly inside the cursor FOR loop, and Oracle rejected it with ORA-00904. I fixed it by wrapping the seven requests in an inline view and sorting outside it.
- **A dirty first run of the Registration Day test.** My first run of the test started with 76 enrollments and 11 log rows, which showed that an earlier run had been committed by mistake. T1 then said `ALREADY ENROLLED` and the log counts were doubled. I could not tell exactly where the commit came from, so I cleaned up the leftovers by hand, checked that the data was back to its original state, confirmed with `SHOW AUTOCOMMIT` that auto-commit was off, and ran the whole test again from a clean start. All the results and screenshots in my report come from that clean run.
- **An empty result grid after a ROLLBACK.** When I ran a SELECT and a ROLLBACK in the same script, the result grid showed no rows. I started printing the checks with `DBMS_OUTPUT` inside the same block, before the rollback, which made the tests reliable.

## What I learned

- A transaction only protects me if I keep one session and nothing commits in between. A single stray commit can leave test data behind, and I only noticed because I printed the row counts at the start of the test.
- `SQL%ROWCOUNT` has to be read straight after the DML statement, before any other SQL runs, or it describes the wrong statement.
- OUT parameters start as NULL, so counters such as `p_changed` must be set to 0 before they are incremented.
- Putting the logic in one place (rules in `fn_can_enroll`, seats in `fn_seats_left`) made the later procedures short and easy to test.
- Testing each object straight after writing it, and writing down what I expect before running it, found problems much sooner than testing everything at the end.

## Notes

- The schema also contains seven functions and procedures from my earlier course work (`FUNC_EMPLOYEE_DETAILS`, `FUNC_EVEN_ODD`, `GET_COURSE_GPA_REPORT`, `PROC_CALCULATOR`, `PROC_EMPLOYEE_DETAILS`, `PROC_EVEN_ODD`, `PROC_GREETINGS`). They show up in the `USER_OBJECTS` check in Phase 4, all `VALID`, and they are not part of this assignment.
- `pr_recalculate_gpa` divides the average from `fn_student_average`, which is already rounded to 2 decimals, by 25 and rounds again. For the lab data this gives the expected GPAs, but rounding twice could differ by 0.01 in rare cases.
