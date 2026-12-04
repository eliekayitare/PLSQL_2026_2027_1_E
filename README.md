Name: Kavumbagu Kenny David | ID: 28373


How to run
Run the SQL scripts in this order:

01_setup_and_baseline.sql – Creates the log table and sequence, then checks the baseline data.
02_functions.sql – Creates and tests the helper functions.
03_procedures.sql – Creates the procedures for logging, enrollment, scores, and GPA.
04_batch_and_reports.sql – Creates and tests the batch GPA recalculation and the course report.
05_registration_day_test.sql – Runs the registration test and rolls back the changes.
How the module is organised
The functions act as building blocks for the rest of the module. fn_can_enroll calls fn_seats_left, pr_enroll_student calls fn_can_enroll and then writes a log row, and the score and GPA procedures call functions instead of repeating their calculations. When a rule changes, it changes in one object.

Baseline results (Phase 0)
Query	Rows	Note
Capacity overview	15	Shows course capacity information.
GPA check	1	Student 1050 had a GPA difference of 0.62.
Waiting for grades	4	Students 1001, 1003, 1007, and 1009.
Design decisions
Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN
VARCHAR2 lets the function return a message naming the rule that failed, which a caller can display or log without translating it first. A BOOLEAN can only say TRUE or FALSE, and the version of Oracle used here will not accept a BOOLEAN function call inside a SQL SELECT at all. BOOLEAN also has no SQL column type, so the value could not be stored without converting it.

Other decisions
%TYPE keeps parameter types consistent with table columns.
DEFAULT NULL makes the logging parameters optional.
IN OUT lets pr_round_score hand the rounded score back.
SQL%ROWCOUNT shows when no enrollment row was updated.
A GPA change is logged only when the value actually changes.
Nothing inside the procedures issues COMMIT or ROLLBACK; transaction control stays with the caller.
Batch GPA recalculation vs the Phase 0 GPA check
The Phase 0 query flagged only students whose GPA differed by more than 0.5. The batch procedure recalculates every eligible active student, which is why 50 GPAs changed. Setting p_min_graded to 3 left fewer students eligible, so 6 GPAs changed.

Registration Day test
The test ran the registration operations in one transaction, checked the results and the log records, then rolled back. The database came back to 75 enrollments and 0 test log rows.

Lessons learned
I now know how to write reusable PL/SQL functions and procedures that carry the registration rules. GPA calculation and cursor-based reporting are the parts I can explain without going back to my notes. Logging and transaction control were the harder ideas, since both depend on where a block ends rather than what it computes.

Challenges faced
Running only part of a PL/SQL block gave me a PLS-00103 error, and executing the complete block fixed it. Making the registration test repeatable came down to ROLLBACK, which undoes the test changes each run and lets the next run start from the same 75 enrollments.