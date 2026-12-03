# INSY 8311 - Database Development with PL/SQL
## Assignment 6(Project):Guarding the Registrar Data- Triggers

**Student Name:** NIYONKURU Patrick  
**Student ID:** 20251SEN018  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment:** Assignment6(Project):Guarding the Registrar Data- Triggers

---



## 1.  How the Triggers Work Together

The triggers across STUDENTS, COURSES, and ENROLLMENTS work together as an automated validation, cascade, and auditing layer coordinated through trg_support_pkg:

-Shared Error & State Coordination (trg_support_pkg): All custom application error codes (-20101 through -20109), the g_maintenance_mode flag (set_maintenance_mode / is_maintenance_mode), and cascade coordination flags live in trg_support_pkg so every trigger enforces the same rules consistently.

-STUDENTS Triggers (Formatting, Validation, and Status Cascade):

Normalizes names with INITCAP and emails with LOWER, while rejecting invalid email formats or disallowed status values (-20101).

When a student's status changes to 'Suspended' (Rule R8), the cascade trigger automatically updates that student's active rows in ENROLLMENTS, which in turn fires the ENROLLMENTS audit trigger so the cascade is fully logged in ENROLLMENT_AUDIT.

-COURSES Triggers (Referential & Capacity Protection):

Prevents deleting a course that still has enrollments (-20106).

Prevents lowering max_students below the number of currently active enrollments in ENROLLMENTS (-20107).

-ENROLLMENTS Triggers (Validation, Grade Derivation, Auditing, and Capacity Enforcement):

Validates student eligibility (Active status -20102 and minimum 3.0 GPA for 500-level courses -20109).

Defaults omitted enrollment_date (SYSDATE) and status ('Active'), validates/rounds scores (-20104), automatically calculates letter grades on score change, and blocks direct manual updates to grade (-20105).

Blocks DELETE on ENROLLMENTS unless maintenance mode is enabled (-20108).

Logs every INSERT, UPDATE, and DELETE into ENROLLMENT_AUDIT, and verifies course seat capacity (-20103) after statement completion.


## 2.  Firing Order for an INSERT on ENROLLMENTS.

When a plain SQL INSERT INTO enrollments (...) VALUES (...) statement runs, Oracle executes the triggers in the following exact sequence:

BEFORE INSERT Statement-Level Trigger (if defined): Runs once before any row processing begins.

BEFORE INSERT Row-Level Validation & Normalization Trigger (trg_enrollments_before_insert — Rule R3 / R11): Fires for each inserted row before the row is written to ENROLLMENTS:

Verifies the student exists and has status = 'Active' (raises -20102 if suspended/inactive).

Verifies that if the course is a 500-level course, the student's GPA is >= 3.0 (raises -20109 if below 3.0).

Assigns default values when omitted: enrollment_date := NVL(:NEW.enrollment_date, SYSDATE) and status := NVL(:NEW.status, 'Active').

If an initial score is included on insert, checks 0 <= score <= 100 (raises -20104 otherwise), rounds it to the nearest 0.5, and computes :NEW.grade.

Row Insertion & Table Constraints: Oracle inserts the row into ENROLLMENTS and validates primary key, foreign key, and check constraints.

AFTER INSERT Row-Level Audit Trigger (trg_enrollments_audit): Fires for each inserted row after row-level validation succeeds:

Writes an audit record into ENROLLMENT_AUDIT capturing the insert action, new_status = :NEW.status, new_score = :NEW.score, new_grade = :NEW.grade, changed_by = USER, and changed_at = SYSTIMESTAMP.

AFTER INSERT Statement-Level Capacity Trigger (trg_enrollments_capacity — Rule R4): Fires once after all rows in the statement have been inserted:

Queries COURSES and ENROLLMENTS (GROUP BY / HAVING COUNT(*) > max_students) to check whether any course exceeded its seat capacity.

If any course exceeds max_students, raises -20103 (c_err_course_full), causing Oracle to roll back the entire INSERT statement—undoing both the row in ENROLLMENTS and the audit record written in step4.

---
## 3 Design Decisions

Centralizing Error Numbers and Maintenance Mode in trg_support_pkg: Keeping error constants (-20101 to -20109) and g_maintenance_mode in one support package avoids magic numbers inside triggers and allows 06_go_live_test.sql to assert exact SQLCODE values cleanly.

Splitting Row-Level Validation, Row-Level Auditing, and Statement-Level Capacity: Separating BEFORE row validation, AFTER row auditing, and AFTER statement capacity checking gives each trigger a clear single purpose and prevents Oracle mutating-table errors (ORA-04091).

Automatic Grade Calculation & Direct Grade Lock: Computing :NEW.grade automatically whenever score changes—while raising -20105 if grade is updated directly—guarantees that score and grade never drift out of sync.

Protecting Historical Enrollments with Maintenance Mode: Blocking DELETE on ENROLLMENTS by default (-20108) while allowing controlled cleanup when trg_support_pkg.set_maintenance_mode(TRUE) is active prevents accidental data loss while keeping administrative maintenance possible.

Two-Cursor Grouping in report_pkg.audit_report: Using an explicit outer cursor (c_audited_enr) for distinct enrollments paired with a parameterized inner cursor (c_audit_rows) groups all audit events per enrollment chronologically and prints clear summary counts (Inserts, Updates,deletes).
  
## 4. Lessons Learned
-Choosing the Right Trigger Timing and Level: BEFORE ... FOR EACH ROW triggers are best for column normalization (INITCAP, LOWER, score rounding) and single-row validation, whereas AFTER statement-level triggers are required for cross-row aggregate rules like seat capacity.

-DDL Boundaries Around ROLLBACK: Because DDL statements trigger an implicit COMMIT, any test that disables a trigger to perform test DML must execute ROLLBACK before re-enabling the trigger so test changes are not committed accidentally.


## 5. Challenges Faced

-A missing space between e.enrollment_id and JOIN caused an error and an omitted SELECT keyword in c_audit_rows caused an error.

## 6. README question 1:
 first try to put the capacity check of rule R4 inside 
trg_enrollments_before_insert, and test it with an INSERT ... SELECT statement. Include a 
screenshot of the error you get, explain what it means, and explain why the statement-level trigger 
solves the problem.

Answer:When the Rule R4 capacity query (SELECT COUNT(*) FROM enrollments WHERE course_id = :NEW.course_id AND status = 'Active') is placed inside the row-level trigger trg_enrollments_before_insert (FOR EACH ROW) and tested with a multi-row INSERT INTO enrollments ... SELECT ... statement, Oracle fails with:
ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it

During a multi-row INSERT ... SELECT statement, Oracle processes rows one by one. While a row-level (FOR EACH ROW) trigger is executing, the ENROLLMENTS table is actively in the middle of being modified ("mutating"). To prevent inconsistent or non-deterministic reads where the active enrollment count would depend on the arbitrary order in which rows are processed, Oracle strictly forbids a row-level trigger from querying (SELECT) or modifying the same table that fired it.

An AFTER INSERT statement-level trigger (without FOR EACH ROW) fires once after the entire INSERT statement has finished inserting all rows into ENROLLMENTS. At that point, the table is no longer mutating and all newly inserted rows are visible in a consistent state. The statement-level trigger can safely query ENROLLMENTS and COURSES to check if any course's active enrollment count now exceeds max_students, and if it does, raise -20103 (c_err_course_full), which automatically rolls back the entire INSERT statement.

## 7. README question 2:
 ALTER TRIGGER is a DDL statement. Explain what that means for any 
uncommitted changes in your session, and why trigger management is therefore kept out of the 
Go-Live test script.

Answer:  In Oracle, every Data Definition Language (DDL) statement—including ALTER TRIGGER ... DISABLE and ALTER TRIGGER ... ENABLE—automatically issues an implicit COMMIT immediately before and immediately after it executes. As a result, any pending, uncommitted INSERT, UPDATE, or DELETE changes in your current session are permanently saved to the database the moment ALTER TRIGGER runs, making it impossible to undo them later with ROLLBACK.

The Go-Live integration test script (06_go_live_test.sql) is designed to run tests G1 through G17 inside a single reversible transaction and then execute ROLLBACK in G18 to restore the database to its clean baseline (75 enrollments and 50 students). If ALTER TRIGGER were included inside 06_go_live_test.sql, its implicit COMMIT would permanently commit all test rows, status cascades, score updates, and audit log entries before G18 could roll them back. 

## 8. README question 3:
Checks in registrar_pkg That Now Overlap with the Triggers:

Rule R3 (Active Student Status Check): Inside registrar_pkg.can_enroll, checking that the student exists and has status = 'Active' before inserting into ENROLLMENTS is now also enforced by trg_enrollments_before_insert (raising -20102).

Rule R4 (Course Seat Capacity Check): Inside registrar_pkg.can_enroll, checking reg_util_pkg.seats_left(p_course_id) > 0 before enrollment is now also enforced at the statement level by trg_enrollments_capacity (raising -20103).

Rule R11 (500-Level Course Minimum GPA >= 3.0 Check): Inside registrar_pkg.can_enroll, verifying that a student enrolling in a 500-level course has gpa >= 3.00 is now also enforced by trg_enrollments_before_insert (raising error.

I would keep those validation checks inside registrar_pkg rather than removing them, for three practical reasons:

Clean Application Error Handling (OUT Messages vs. Unhandled Exceptions): registrar_pkg.enroll_student is designed to return a user-friendly status string via p_message OUT VARCHAR2 without throwing an unhandled ORA error exception to calling applications. Keeping the checks in can_enroll allows enroll_student to catch invalid requests gracefully before attempting the INSERT.

Logging Rejected Attempts & Session Statistics: In Assignment 5, when can_enroll rejects an enrollment, registrar_pkg logs the rejection (c_act_enroll_rejected) into REGISTRAR_LOG and increments the session counter g_cnt_enr_rejected. If those checks were removed and left solely to triggers, a trigger's RAISE_APPLICATION_ERROR would roll back the statement before registrar_pkg could record the rejection in REGISTRAR_LOG (unless autonomous transactions were added).