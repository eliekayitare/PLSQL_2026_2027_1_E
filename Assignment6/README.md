INSY 8311 — Assignment 6: Guarding the Registrar Data - Triggers

Student Name: Senga Samuel Beni 
Student ID: 24002 
Branch: 24002_senga_samuel_beni_assignment6

Project Overview:
 In earlier assignments, Registrar business rules were enforced only inside PL/SQL procedures and packages, leaving the underlying tables exposed when staff modified records directly in SQL Developer. In Assignment 6, all validation, normalization, auditing, cascading, course capacity, and maintenance-mode rules were moved directly into the Oracle XEPDB1 database using row-level and statement-level triggers supported by trg_support_pkg and report_pkg, ensuring every INSERT, UPDATE, and DELETE on STUDENTS, COURSES, and ENROLLMENTS is automatically protected regardless of how changes are executed.
QUESTIONS 
Question 1: first try to put the capacity check of rule R4 inside trg_enrollments_before_insert, and test it with an INSERT ... SELECT statement. Include a screenshot of the error you get, explain what it means, and explain why the statement-level trigger solves the problem
 
•  What the error means: During a multi-row DML statement, ENROLLMENTS is actively being modified row by row and is in an inconsistent, mid-statement state. Oracle prevents a row-level trigger from querying the same table it is currently modifying because the row counts returned would depend on the internal order in which rows are processed, which could yield inconsistent or non-deterministic results.
•  Why a statement-level trigger solves the problem: An AFTER INSERT OR UPDATE OF status ON enrollments statement-level trigger (trg_enrollments_capacity) executes only once after all rows in the SQL statement have finished modifying ENROLLMENTS. Because the table is no longer mutating at that point, the trigger can safely execute a single GROUP BY and HAVING COUNT(*) > max_students query across the final post-statement rows. If any course exceeds its seat limit, calling trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, ...) rolls back the entire INSERT or UPDATE statement atomically. 
Question 2: ALTER TRIGGER is a DDL statement. Explain what that means for any uncommitted changes in your session, and why trigger management is therefore kept out of the Go-Live test script.
•  What this means for uncommitted changes in your session: In Oracle Database, every DDL statement automatically executes an implicit COMMIT immediately before and immediately after running. Any pending, uncommitted INSERT, UPDATE, or DELETE changes in the current session are permanently saved to the database the moment ALTER TRIGGER runs, making it impossible to undo those earlier changes with ROLLBACK.
•  Why trigger management is kept out of the Go-Live test script: 06_go_live_test.sql runs all Go-Live test cases (G1–G17) inside a single uncommitted transaction and relies on a final ROLLBACK (G18) to return the database to its exact baseline state (75 enrollments, 50 students, 35 seats on course 115, and 0 audit rows). If ALTER TRIGGER were placed inside 06_go_live_test.sql, its implicit COMMIT would permanently save the test modifications and audit rows before ROLLBACK could execute, corrupting the baseline dataset. Separating trigger management into 07_trigger_management.sql preserves clean transactional rollback in the Go-Live test suite.
Question 3: now that the triggers enforce rules R3, R4 and R11, which checks inside your Assignment 5 registrar_pkg have become redundant? Explain whether you would remove them or keep them, and why.
Because the new database triggers enforce rules R3, R4, and R11 automatically on every INSERT and UPDATE to ENROLLMENTS, the following pre-validation checks inside registrar_pkg (specifically within enroll_student and related enrollment procedures) now duplicate trigger logic:
1.	Active Student Status Check (Rule R3): Checking that STUDENTS.status = 'Active' before inserting an enrollment (now enforced by trg_enrollments_before_insert, raising -20102).
2.	Course Seat Capacity Check (Rule R4): Counting Active enrollments against COURSES.max_students before enrolling a student (now enforced by trg_enrollments_capacity, raising -20103).
3.	500-Level Course GPA Prerequisite Check (Rule R11): Checking that a student's GPA >= 3.0 when enrolling in a 500-level course (now enforced by trg_enrollments_before_insert, raising -20109).
•  Whether to keep or remove them, and why:Keep them in registrar_pkg rather than removing them, following a defense-in-depth design:
1.	Fail-Fast & Cleaner API Feedback: Checking rules at the package entry point lets registrar_pkg reject invalid requests immediately with tailored procedural error handling before executing DML or firing downstream triggers.
2.	Safety During Trigger Maintenance: As demonstrated in Phase 5.2 (ALTER TRIGGER ... DISABLE), DBAs occasionally disable triggers temporarily during maintenance or bulk operations. Keeping the checks in registrar_pkg ensures application callers remain protected even if a trigger is temporarily disabled, while the triggers guarantee enforcement when someone bypasses registrar_pkg via direct SQL.
3.	Zero Functional Conflict: Both registrar_pkg and the triggers enforce identical business thresholds; keeping the package checks intact preserves backward compatibility for existing Assignment 5 callers without interfering with trigger execution.
In your README, record how many rows each query returned.
 

13 Rows