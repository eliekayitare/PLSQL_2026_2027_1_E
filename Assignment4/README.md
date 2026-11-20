# Assignment 4 - The AUCA Registrar Module

Name: Obay Eljinaid Benoof Abbas | ID: 28801  
Course: INSY 8311 - Database Development with PL/SQL

---

## 1. How the module is organised

| File | What it contains |
|---|---|
| 01_setup_and_baseline.sql | REGISTRAR_LOG, REGISTRAR_LOG_SEQ, three baseline queries |
| 02_functions.sql | fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, fn_can_enroll |
| 03_procedures.sql | pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, pr_recalculate_gpa |
| 04_batch_and_reports.sql | pr_recalculate_all_gpas, pr_course_report |
| 05_registration_day_test.sql | Registration Day test, ends with ROLLBACK |

The scripts must run in this order because each file uses objects created by the files before it. If an object is missing, the next one compiles with errors or fails when it runs. For example, pr_log_action (file 03) inserts into REGISTRAR_LOG and uses REGISTRAR_LOG_SEQ (file 01), and pr_enroll_student (file 03) calls fn_can_enroll (file 02). The batch procedure in file 04 calls pr_recalculate_gpa from file 03, and the test in file 05 uses everything.

I worked in the schema of my SQL Developer connection `system_xepdb1`, which is the SYSTEM user in the XEPDB1 pluggable database. The course tables (students, courses, enrollments) and all the objects I created live in that schema.

## 2. Design decisions

### Why fn_can_enroll returns VARCHAR2 and not BOOLEAN

BOOLEAN is a PL/SQL data type. It works inside PL/SQL blocks (like IF conditions, variables, or function parameters), but plain SQL does not support it. Calling a BOOLEAN function inside a SELECT statement fails with `ORA-00902: invalid datatype` in Oracle. That would stop the Registrar from checking a student with a simple query like `SELECT fn_can_enroll(1001, 101) FROM dual;`.

VARCHAR2 works in both SQL and PL/SQL. It also gives more useful information than TRUE or FALSE. Instead of just saying yes or no, the function returns `'OK'` or one of the six exact rejection reasons (`STUDENT NOT FOUND`, `COURSE NOT FOUND`, `STUDENT NOT ACTIVE`, `ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`). The Registrar can read the reason directly, and pr_enroll_student writes that same reason into the log.

### Other decisions

The functions do not modify any data because a function called from a SELECT query should only calculate and return a value. If a query could change data, the results would be unpredictable, and Oracle blocks DML inside functions called from queries.

The procedures do not use COMMIT or ROLLBACK (following rule R9) because the caller owns the transaction. The caller can run multiple procedures together and decide at the end whether to save or undo everything, which is how the Registration Day test works with its final ROLLBACK. If a procedure committed on its own, the caller could not undo the work.

pr_enroll_student calls fn_can_enroll instead of repeating the validation checks so that the rules stay in one place. If a rule changes, I only update one function and every caller gets the new rule. It also makes the procedure shorter and easier to read.

In pr_record_score, the procedure updates the enrollment row using `p_enrollment_id` and checks `SQL%ROWCOUNT = 0` right after the UPDATE. If no row was updated because the enrollment ID does not exist, it logs a `SCORE_REJECTED` entry and continues instead of crashing the script.

## 3. Testing and results

### Phase 0 compared with Phase 3

Facts from my output:
- Baseline: 50 students, 15 courses, 75 enrollments.
- Phase 0 GPA check: one student, 1050 (stored 3.00, calculated 3.62).
- pr_recalculate_all_gpas with the default p_min_graded: changed = 50, unchanged = 0.
- pr_recalculate_all_gpas with p_min_graded => 3: changed = 6, unchanged = 0.
- The 6 students in the second call: 1001, 1002, 1004, 1005, 1006, 1008.

The Phase 0 query only reports students whose stored GPA differs from the calculated GPA by more than 0.5. Only student 1050 passed that limit (3.62 - 3.00 = 0.62). The batch procedure has no tolerance limit: it updates every student whose stored GPA does not match the calculated GPA. The stored GPAs in the initial table were not calculated from the actual course grades (some differed by up to 0.44), so all 50 students were updated.

With `p_min_graded => 3`, the procedure only recalculates GPAs for students who have at least 3 graded enrollments. Only 6 students met that condition. Student 1050 had fewer than 3 graded enrollments, so 1050 was skipped even though its stored GPA was wrong.

I ran a ROLLBACK between the two calls to undo the GPA updates from the first call and reset the data. Without that ROLLBACK, the first call would have already fixed all 50 GPAs, and the second call would have found nothing to change.

### Phase 4

Facts from my output:
- All 15 tests T1-T15 matched the expected results. T10 and T11 gave a longer message with the same meaning.
- Log rows: ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2.
- After ROLLBACK: 75 enrollments, 0 log rows, student 1049 returned to Active, and course 115 returned to max_students 35.
- The log_id values of the test run were 371-383, and the new enrollment got enrollment_id 86.

The log_id numbers are high because Oracle sequences are not part of a transaction. When ROLLBACK undoes the inserts, the sequence numbers already generated by NEXTVAL are not returned. My earlier test runs used up the lower numbers, so this run continued from 371. Gaps in sequence numbers are normal.

Because the script ends with ROLLBACK and cleans up all test changes, the database returns to its original state after the run (75 enrollments, 0 log rows, student 1049 back from Suspended to Active, and course 115 back from max_students 3 to 35).

### Something I noticed in the data

Fact from my output: enrollment 2 has score 88 and a stored grade A, but fn_letter_grade(88) returns B.

Rule R6 says that the letter grade must be calculated from the score using the grading scale, where 88 falls in the B range. So the function is correct and the stored grade A in the initial data is wrong. I did not modify the stored data because the assignment is about building the module on top of the given tables. Changing the seed data would hide the issue and change my baseline results, so I reported it here instead.

## 4. Lessons learned

I learned how IN, OUT, and IN OUT parameters work. IN passes a value into the subprogram, OUT returns a value to the caller, and IN OUT does both, which I used to track the changed and unchanged counts in the batch procedure. I also practiced positional and named notation (such as `p_min_graded => 3`), which makes calls clearer when skipping default parameters. I saw that DDL statements like CREATE commit automatically and cannot be undone with ROLLBACK, unlike INSERT or UPDATE. Finally, using a cursor in pr_course_report showed me how to loop through enrolled students row by row to build a formatted report.

## 5. Challenges I faced

At the beginning, I was not sure which connection I was using in SQL Developer, so my objects and tables did not match until I switched to `system_xepdb1`. Also, when I ran file 01 by itself, some existing procedures became INVALID and had to be recompiled. In addition, some `.sql` files opened in MySQL Workbench by default when double-clicked, so I had to open them directly inside SQL Developer, and at one point the content of file 04 got swapped in my editor tab before I fixed it. Finally, I used the Run Script button instead of Run Statement in SQL Developer so that complete files would execute properly.