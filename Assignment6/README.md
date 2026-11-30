rerequisites & Database Configuration
1.	Ensure that the Oracle Database (XE / XEPDB1) is up and running on your machine.
2.	Open Oracle SQL Developer and connect to your database with the lecturer user (your local system connection).
3.	Make sure that the necessary sample schema tables (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) are created with records inserted, and that your Assignment 5 packages (reg_constants_pkg, reg_util_pkg, registrar_pkg, and report_pkg) are already compiled and VALID.
Assignment Structure & Submitted Files


All assignment files are located within the Assignment6 folder under your own Git branch (29545_shema_cedric_assignment6):
•	01_setup_and_baseline.sql: Creates ENROLLMENT_AUDIT table, ENROLLMENT_AUDIT_SEQ sequence, and runs the 3 Phase 0 baseline data-quality queries.
•	02_trg_support_pkg.sql: Creates trg_support_pkg (error constants -20101 to -20109, raise_error, and maintenance mode flag/procedures).
•	03_validation_triggers.sql: Creates row-level BEFORE validation triggers (trg_students_validate, trg_enrollments_before_insert, trg_enrollments_score, trg_courses_protect).
•	04_audit_cascade_triggers.sql: Creates audit, cascade, statement-level capacity, and maintenance mode triggers (trg_enrollments_audit, trg_students_status_cascade, trg_enrollments_capacity, trg_enrollments_maintenance).
•	05_report_pkg_audit.sql: Recreates report_pkg adding the cursor-based audit_report procedure.
•	06_go_live_test.sql: Runs the end-to-end Go-Live test suite (G1 to G18) using plain SQL inside one transaction ending with ROLLBACK.
•	07_trigger_management.sql: DBA script to inspect triggers, test disabling/enabling trg_enrollments_audit, verify object statuses, and re-run baseline queries.
•	29545_shema_cedric_assignment6.pdf: Final verification report containing all code, test screenshots, and Go-Live results.
•	README.md: Guide on how to run the scripts, trigger execution flow, design decisions, and answers to Phase 3 & 5 questions.


How to Execute the SQL Scripts
Method 1: Executing Statements Individually (For Verification Purpose)
1.	Open Oracle SQL Developer and run SET SERVEROUTPUT ON SIZE UNLIMITED; so trigger and report messages display properly.
2.	Open the SQL scripts in numerical order (01 through 07).
3.	Select your lecturer connection from the connection dropdown in the top right corner of the worksheet.
4.	Highlight or move to a particular SQL query or PL/SQL block.
5.	Execute the block by pressing Ctrl + Enter (or Cmd + Enter on Mac) or clicking Run Statement.
6.	Check the Query Result or Script Output window for verification output.
Method 2: Running Each Script in One Go (Sequential Order)
1.	Open each file in Oracle SQL Developer strictly in numerical order (01_setup_and_baseline.sql $\rightarrow$ 02_trg_support_pkg.sql $\rightarrow$ 03_validation_triggers.sql $\rightarrow$ 04_audit_cascade_triggers.sql $\rightarrow$ 05_report_pkg_audit.sql $\rightarrow$ 06_go_live_test.sql $\rightarrow$ 07_trigger_management.sql).
2.	Press F5 (or click the Run Script icon in the worksheet toolbar) for each file.
3.	Check the Script Output tab at the bottom to confirm zero compilation errors and verify all PASS results.


Important Execution Points & Project Notes
•	Phase 0 Baseline Row Counts:
o	Query 1 (Grade Mismatches): Returned 13 rows (stored grades that did not match the score-based grading scale).
o	Query 2 (Capacity Check): Returned 0 rows (no rows selected — no courses exceeded max_students).
o	Query 3 (Student Name/Email Formatting): Returned 0 rows (no rows selected — all existing names and emails followed proper case/lowercase formatting).
•	Trigger Firing Order on INSERT into ENROLLMENTS:
1.	trg_enrollments_maintenance (BEFORE STATEMENT): Blocks DML if maintenance mode is TRUE (-20108).
2.	trg_enrollments_before_insert (BEFORE ROW): Sets default enrollment_date/status, checks student is 'Active' (-20102), and checks GPA $\ge 3.0$ for 500-level courses (-20109).
3.	trg_enrollments_score (BEFORE ROW): Validates score 0–100 (-20104), rounds to nearest 0.5, and computes grade via reg_util_pkg.
4.	trg_enrollments_audit (AFTER ROW): Logs 'I' and :NEW values into ENROLLMENT_AUDIT.
5.	trg_enrollments_capacity (AFTER STATEMENT): Verifies Active count $\le$ max_students (-20103), rolling back if exceeded.
•	Design Decisions & Lessons Learned:
o	Centralized all error codes (-20101 to -20109) and messages in trg_support_pkg, kept g_maintenance_mode private in the package body, and reused reg_util_pkg rounding/grading helpers.
o	Learned how cascading triggers interact (updating STUDENTS.status fires trg_students_status_cascade, which updates ENROLLMENTS and automatically triggers trg_enrollments_audit) and why triggers must never contain COMMIT or ROLLBACK.
•	Go-Live Test Observations (06_go_live_test.sql):
o	All tests (G1–G18) passed. On my schema instance (70 total enrollments, 66 with non-null scores), G1 updated 66 rows and G17 recorded I=1, U=68, D=0 (66 from G1 + 1 cascade drop in G7 + 1 score update in G12). G18 verified that ROLLBACK restored all original counts (70 enrollments, 50 students, 35 seats for course 115, and 0 audit rows).

--	Answers to Phase 3 & Phase 5 Questions:
o	Question 1 (Mutating-Table Error ORA-04091): Placing the capacity check inside trg_enrollments_before_insert (a row-level trigger) fails with ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it when running a multi-row INSERT ... SELECT, because Oracle prevents row-level triggers from querying the same table currently being modified. Moving the check to trg_enrollments_capacity (AFTER INSERT OR UPDATE OF status statement-level trigger) resolves this because the statement has finished modifying rows, allowing a safe GROUP BY / HAVING query across the table.
o	Question 2 (DDL Implicit Commit in Trigger Management): ALTER TRIGGER is a DDL statement, which automatically executes an implicit COMMIT before and after running. Keeping trigger management inside 07_trigger_management.sql instead of 06_go_live_test.sql ensures the Go-Live test remains a single atomic transaction that can cleanly ROLLBACK all test data without prematurely committing changes.
o	Question 3 (Redundant Checks in registrar_pkg): Checks for student 'Active' status (R3), course seat capacity (R4), 500-level GPA prerequisite (R11), and score range/rounding/grading (R5) inside registrar_pkg are now enforced at the database level by triggers. I would keep them in registrar_pkg as defense-in-depth—they provide immediate validation before hitting DML, give clearer application-layer feedback, and keep data protected even if triggers are temporarily disabled during DBA maintenance.

