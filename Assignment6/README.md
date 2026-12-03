
# Assignment 6 (Project): Guarding the Registrar Data – Triggers 
* **Student1 Name:** Jean D'Amour NDAGIJIMANA
* **Student ID:** 20251SEN017
* **Course:** DATABASE DEVELOPMENT WITH PL/SQL
* **Course code:** INSY8311

---

## 1.  Project Overview

* **PURPOSE:** Assignment 6 (Guarding the Registrar Data – Triggers) strengthens the Registrar Module built in Assignments 4 and 5 by enforcing business rules R1–R11 directly inside the Oracle database engine. Rather than relying solely on application-level packages, database triggers automatically validate, normalize, cascade, and audit every INSERT, UPDATE, and DELETE executed against STUDENTS, COURSES, and ENROLLMENTS.
* **Why Database Triggers Are Necessary & How They Protect Data:** In Assignments 4 and 5, validation rules existed only inside registrar_pkg. Any user or administrator connecting directly via SQL Developer or SQL*Plus could bypass registrar_pkg and run raw DML statements—introducing inconsistent student formatting, mismatched letter grades, over-enrolled courses, or unlogged changes. Database triggers eliminate this bypass vulnerability because Oracle executes them automatically at the table and statement level regardless of which client tool, script, or session modifies the data.


---

## 2.How the Triggers Work Together


## 2.1.Shared Foundation(trg_support_pkg & reg_util_pkg)
* **Centralized Error Handling (trg_support_pkg):** Every trigger raises exceptions through trg_support_pkg.raise_error using standardized error constants (-20101 through -20109), ensuring consistent ORA-201xx error formatting across all tables and operations.   
* **Global Maintenance Guard (trg_support_pkg):** A private package-level boolean flag (set_maintenance_mode / is_maintenance_mode) allows the Registrar to freeze all DML on ENROLLMENTS cleanly (-20108) without disabling individual triggers.
* **Reusable Formatting & Grading (reg_util_pkg):**Triggers reuse reg_util_pkg.round_score and reg_util_pkg.letter_grade from Assignment 5 so score rounding and grade calculation remain identical everywhere.

## 2.2.Cross-Table Coordination (STUDENTS, COURSES, and ENROLLMENTS)
* **Student Data Hygiene & Status Cascading(STUDENTS, ENROLLMENTS):** trg_students_validate (BEFORE INSERT OR UPDATE on STUDENTS) normalizes names (TRIM/INITCAP), lowercases emails, validates email structure and allowed statuses, and defaults missing statuses to 'Active' (R1),When an existing student's status changes from 'Active' to 'Inactive', 'Suspended', or 'Graduated', trg_students_status_cascade (AFTER UPDATE OF status on STUDENTS with a WHEN clause) automatically updates that student's 'Active' rows in ENROLLMENTS to 'Dropped' (R8) and those cascaded UPDATE statements automatically fire the ENROLLMENTS triggers (trg_enrollments_maintenance and trg_enrollments_audit), recording the status transition in ENROLLMENT_AUDIT (R7, R10).   
* **Course Referential & Capacity Protection (COURSES , ENROLLMENTS):** trg_courses_protect (BEFORE DELETE OR UPDATE OF max_students on COURSES) blocks deleting any course that still has rows in ENROLLMENTS (-20106) and blocks lowering max_students below the course's current 'Active' enrollment count (-20107) (R9) BUT when enrollments are added or reactivated in ENROLLMENTS, trg_enrollments_capacity (AFTER INSERT OR UPDATE OF status statement-level trigger) checks COURSES.max_students against 'Active' enrollment counts so capacity can never be breached from either side (R4).   
* **Enrollment Lifecycle & Audit Trail (ENROLLMENTS, ENROLLMENT_AUDIT):**Every DML operation on ENROLLMENTS is screened by maintenance mode (R10), defaulted and checked for student eligibility (R2, R3, R11), validated for score/grade integrity (R5, R6), recorded in ENROLLMENT_AUDIT (R7), and verified at the statement boundary for course seat limits (R4).


---

## 3.Firing Order for an INSERT on ENROLLMENTS



When a user runs an INSERT on ENROLLMENTS, Oracle executes the four trigger timing levels in strict sequence:

##3.1.BEFORE STATEMENT — trg_enrollments_maintenance (R10):

* ** Fires once before Oracle processes any row.
* ** Calls trg_support_pkg.is_maintenance_mode: ** if TRUE, raises -20108 (c_err_maintenance_mode) and aborts immediately.

##3.2.BEFORE ROW — trg_enrollments_before_insert & trg_enrollments_score (R2, R3, R5, R11):

* ** Fires once per inserted row before the row is written:**trg_enrollments_before_insert fills missing enrollment_date (SYSDATE) and status ('Active'), and validates that the student is 'Active' (-20102) and meets the 3.0 GPA requirement for 500-level courses (-20109) and also trg_enrollments_score validates any supplied score (0–100, -20104), rounds it via reg_util_pkg.round_score, and assigns :NEW.grade via reg_util_pkg.letter_grade.

##3.3.AFTER ROW — trg_enrollments_audit (R7):

* ** Fires once per inserted row after row-level validation and constraints succeed.
* ** Inserts a new record into ENROLLMENT_AUDIT with action = 'I' and the :NEW values of status, score, and grade.

##3.4.AFTER STATEMENT — trg_enrollments_capacity (R4):

* ** Fires once after all rows in the INSERT statement have been processed.
* ** Executes a GROUP BY / HAVING check across COURSES and ENROLLMENTS; if any course now exceeds max_students, it raises -20103 (c_err_course_full), rolling back the entire statement (including all rows and audit entries created in steps 2 and 3).



---

## 4. README QUESTION AND THEIR ANSWERS, IMPLEMENTATION and DESIGN DECISION


## 4.1.Phase 0: Setup and SQL Baseline 
* **Implementation: ** Phase 0 creates the ENROLLMENT_AUDIT table and ENROLLMENT_AUDIT_SEQ sequence to store before-and-after change records for enrollment DML operations. It also runs three baseline diagnostic SQL queries against the existing STUDENTS, COURSES, and ENROLLMENTS tables before any triggers are installed. 
* **Design decision:** Foreign-key constraints were intentionally omitted from ENROLLMENT_AUDIT so historical audit entries survive even when an enrollment row is deleted. Database-level defaults (USER and SYSTIMESTAMP) were placed directly on the audit columns so caller code cannot spoof who made a change or when it occurred. Capturing baseline counts before any triggers exist provides an objective pre-trigger reference point for verifying cleanup during testing.

## 4.2.Phase 1: trg_support_pkg, Error Codes and Maintenance Mode
* **Implementation: ** Phase 1 implements trg_support_pkg (specification and body) to define custom error constants from -20101 through -20109, format exceptions through raise_error, and manage session maintenance mode via set_maintenance_mode and is_maintenance_mode. A private lookup function in the package body maps each error constant to standard message text before invoking RAISE_APPLICATION_ERROR. An anonymous test block verifies raise_error across error codes and confirms that reg_util_pkg.round_score and reg_util_pkg.letter_grade from Assignment 5 operate as expected.
* **Design decision:** Centralizing error constants in trg_support_pkg eliminates hardcoded negative numbers across triggers and ensures consistent ORA-201xx error messages. Storing the maintenance flag as a private variable in the package body prevents direct external mutation and requires controlled toggling through set_maintenance_mode. All package subprograms avoid COMMIT and ROLLBACK so they remain safe to invoke inside trigger execution contexts.

## 4.3.Phase 2: Row-Level Validation Triggers, BEFORE
* **Implementation: ** Phase 2 implements four BEFORE row-level triggers (trg_students_validate, trg_enrollments_before_insert, trg_enrollments_score, and trg_courses_protect) across STUDENTS, ENROLLMENTS, and COURSES. These triggers normalize incoming attributes (TRIM, INITCAP, LOWER, default statuses, rounded scores, and derived letter grades) and reject invalid writes using trg_support_pkg.raise_error. Each trigger uses BEFORE ROW timing and DML/column predicates (INSERTING, UPDATING, DELETING, UPDATE OF) so validation executes only for relevant operations and columns.
* **Design decision:** BEFORE ROW timing was chosen so triggers can modify :NEW column values in place and reject invalid rows before table writes occur. Scoping UPDATE OF clauses to specific columns prevents unnecessary trigger execution when unrelated columns are updated. Foreign keys are left to handle unknown parent IDs so triggers focus on business rules, while course deletions are intercepted in PL/SQL to return a clear domain error rather than ORA-02292.

## 4.4.Phase 3: Audit, Cascade and Statement-Level Triggers
* **Implementation: ** Phase 3 implements trg_enrollments_audit, trg_students_status_cascade, trg_enrollments_capacity, and trg_enrollments_maintenance to handle post-validation auditing, cascading status updates, and statement-level rules. trg_enrollments_audit records 'I', 'U', and 'D' operations in ENROLLMENT_AUDIT with :OLD and :NEW values after row-level validation succeeds. trg_students_status_cascade uses a header WHEN clause to cascade 'Dropped' status to active enrollments when a student leaves 'Active' status, while trg_enrollments_maintenance and trg_enrollments_capacity enforce maintenance mode (BEFORE STATEMENT) and seat capacity (AFTER STATEMENT).
* **Design decision:** AFTER ROW timing was chosen for trg_enrollments_audit so only rows that pass validation and carry finalized :NEW values are recorded. A WHEN clause was added to trg_students_status_cascade to skip unnecessary PL/SQL execution when status changes do not leave 'Active'. Maintenance mode was placed in a BEFORE STATEMENT trigger to reject blocked statements immediately, whereas capacity checking was placed in an AFTER STATEMENT trigger to avoid ORA-04091 mutating-table errors.

##4.4.1.README Question 1: Mutating-Table Error When Testing R4 in a Row-Level Trigger.

* **Observed Error (INSERT ... SELECT test):** Error starting at line : 71 in command -
INSERT INTO enrollments (student_id, course_id, enrollment_date, status)
SELECT s.student_id,
       c.course_id,
       SYSDATE,
       'Active'
  FROM students s
 CROSS JOIN courses c
 WHERE s.status = 'Active'
   AND c.course_id = 101
   AND ROWNUM <= 3
Error at Command Line : 71 Column : 13
Error report -
SQL Error: ORA-04091: table SYSTEM.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "SYSTEM.TRG_ENROLLMENTS_BEFORE_INSERT", line 47
ORA-04088: error during execution of trigger 'SYSTEM.TRG_ENROLLMENTS_BEFORE_INSERT'

https://docs.oracle.com/error-help/db/ora-04091/04091. 00000 -  "table %s.%s is mutating, trigger/function may not see it"
*Cause:    A trigger (or a user defined PL/SQL function that is referenced in
           this statement) attempted to look at (or modify) a table that was
           in the middle of being modified by the statement which fired it.
*Action:   Rewrite the trigger (or function) so it does not read that table.

More Details :
https://docs.oracle.com/error-help/db/ora-04091/
https://docs.oracle.com/error-help/db/ora-06512/
https://docs.oracle.com/error-help/db/ora-04088/

Rollback complete.

* **Why Row-Level Causes ORA-04091 & Why Statement-Level Solves It: **When trg_enrollments_before_insert (a row-level trigger on ENROLLMENTS) queries ENROLLMENTS during a multi-row INSERT ... SELECT statement, Oracle raises ORA-04091 because ENROLLMENTS is mid-modification and its intermediate row state is inconsistent across rows. Moving the capacity check to trg_enrollments_capacity (AFTER INSERT OR UPDATE OF status ON enrollments at the statement level) solves the issue because all row changes in the statement have completed before the trigger runs, allowing Oracle to query the stable table state with GROUP BY / HAVING and roll back the entire statement if any course exceeds max_students.

## 4.5.Phase 4: Audit Report
* **Implementation: ** Phase 4 extends the Assignment 5 report_pkg package specification and body by adding the audit_report procedure with a default p_since parameter set to TRUNC(SYSTIMESTAMP). The procedure uses an explicit outer cursor (OPEN, FETCH, CLOSE) over distinct audited enrollments since p_since paired with a parameterized inner cursor FOR loop over chronological audit entries. Inside the inner loop, a CASE statement counts 'I', 'U', and 'D' actions and prints summary totals after detailing each enrollment's changes.
* **Design decision:** Combining an explicit outer cursor with a parameterized inner cursor FOR loop structures the report cleanly around each enrollment rather than dumping flat log rows. Defaulting p_since to TRUNC(SYSTIMESTAMP) makes same-day reporting effortless while allowing custom timestamps when needed. Keeping audit_report inside report_pkg maintains a unified reporting package across Assignments 5 and 6.

## 4.6.Phase 5: Go-Live Test and Trigger Management 
* **Implementation: ** Phase 5 implements 06_go_live_test.sql to execute 18 plain-SQL tests (G1–G18) in a single transaction that bypasses registrar_pkg, dynamically resolves generated IDs, reports audit activity via report_pkg.audit_report, and rolls back changes at G18. Each test runs inside its own inner block where expected errors match SQLCODE against trg_support_pkg constants and print PASS or FAIL. Phase 5 also implements 07_trigger_management.sql to inspect USER_TRIGGERS, temporarily disable and re-enable trg_enrollments_audit to prove auditing stops while disabled, verify VALID and ENABLED states, and re-run the baseline queries.
* **Design decision:**Dynamic SQL lookups were used instead of hardcoded IDs so 06_go_live_test.sql can be re-run cleanly across multiple test executions. Running G1–G17 inside a single transaction allows report_pkg.audit_report to inspect active audit entries before G18 rolls back all test changes. Separating ALTER TRIGGER into 07_trigger_management.sql prevents DDL auto-commits from interfering with Go-Live rollback verification, while retaining duplicate registrar_pkg checks preserves defense-in-depth.

## 4.6.1.README Question 2 
* **Why ALTER TRIGGER (DDL) Must Stay Outside 06_go_live_test.sql: ** ALTER TRIGGER is a DDL (Data Definition Language) statement. In Oracle, every DDL statement executes an implicit COMMIT immediately before and after running. Placing ALTER TRIGGER inside 06_go_live_test.sql would permanently commit uncommitted test changes from G1–G16, preventing G18's ROLLBACK from restoring the database to its clean baseline state. Keeping ALTER TRIGGER in 07_trigger_management.sql preserves transaction atomicity during Go-Live testing.

## 4.6.1.README Question 3 

##4.6.1.1.Which Checks in registrar_pkg Become Redundant?
* **Rule R3 (Active Student Check): ** Any check in registrar_pkg (such as during course enrollment) that verifies whether a student's status is 'Active' before allowing enrollment—now also enforced on every INSERT by trg_enrollments_before_insert (c_err_student_not_active / -20102).
* **Rule R4 (Course Capacity Check): ** Any check in registrar_pkg that counts 'Active' enrollments against COURSES.max_students before enrolling a student—now also enforced after INSERT or UPDATE OF status by trg_enrollments_capacity (c_err_course_full / -20103)
* **Rule R11 (500-Level Course GPA Check): **Any check in registrar_pkg that verifies whether a student has a GPA of at least 3.0 before enrolling in a 500-level course—now also enforced on every INSERT by trg_enrollments_before_insert (c_err_gpa_too_low / -20109).

#4.6.1.2. Keep or Remove Them? and why ?
* **Keep or Remove Them? ** I kept these checks in registrar_pkg (rather than deleting them), while noting how they interact with the triggers.
* **Why keep Them? ** Keeping the R3, R4, and R11 checks inside registrar_pkg alongside the new database triggers provides defense in depth by catching violations early in the procedural layer while triggers block direct SQL changes in tools like SQL Developer. Package procedures can cleanly validate preconditions before multi-step logic or structured responses, leaving triggers as a reliable database-level safety net. Retaining the existing checks also preserves backward compatibility and stability with your Assignment 5 registrar_pkg implementation. Although maintaining rules in two places can introduce duplicate SELECT queries and extra maintenance overhead when calling registrar_pkg, those trade-offs are worthwhile for stronger data protection. Overall, combining package checks with database triggers balances clean application behavior with strict, inescapable enforcement of your Registrar rules.

---


## 6.Challenges Encountered

* **Mutating-Table Errors (ORA-04091) on Capacity Checks: **  Querying ENROLLMENTS inside a row-level trigger while a multi-row INSERT ... SELECT or UPDATE is mutating ENROLLMENTS triggers ORA-04091, requiring the R4 capacity check to move to an AFTER statement-level trigger (trg_enrollments_capacity) instead.
* **Package & Identifier Typos During Compilation: ** Small naming or spelling mistakes—such as a typo in a package reference (rg_support_pkg instead of trg_support_pkg) or compiling dependent triggers before trg_support_pkg is compiled—cause compilation errors that block trigger creation.
* **Trigger Firing Order & Cascading Updates: ** Coordinating BEFORE and AFTER triggers across statement and row levels (and handling trg_students_status_cascade updating ENROLLMENTS rows to 'Dropped', which in turn fires ENROLLMENTS triggers) requires careful tracking of execution order.
* **Score Rounding vs. Grade Enforcement (R5 and R6): ** Ensuring trg_enrollments_score rounds scores with reg_util_pkg.round_score and derives :NEW.grade via reg_util_pkg.letter_grade without falsely blocking legitimate score updates while still rejecting standalone grade edits (-20105) takes careful predicate (INSERTING, UPDATING('SCORE'), UPDATING('GRADE')) logic.
* **DDL Auto-Commit & Transaction Rollback Verification: **Because ALTER TRIGGER is DDL and implicitly commits session changes, keeping trigger management (07_trigger_management.sql) separate from 06_go_live_test.sql is essential so the Go-Live test can run in a single transaction, call report_pkg.audit_report, and cleanly ROLLBACK back to baseline counts.



---

## 7. Lessons Learned

* **BEFORE vs. AFTER Triggers:** Learned to use BEFORE triggers to normalize or reject invalid data before it is written (:NEW assignment in R1, R2, R5) and AFTER triggers to record committed row states in audit tables (R7) or cascade changes to child tables (R8).
* **Row-Level vs. Statement-Level Triggers & Mutating Tables (ORA-04091):** Understood why row-level triggers cannot query their own mutating table during multi-row DML and how statement-level AFTER triggers (trg_enrollments_capacity) and BEFORE triggers (trg_enrollments_maintenance) solve aggregate checks and session-wide guards cleanly.
* **DML Predicates & WHEN Clauses:** Used INSERTING, UPDATING('SCORE'), UPDATING('GRADE'), and DELETING to handle multi-event triggers (trg_enrollments_score, trg_courses_protect, trg_enrollments_audit), and used a row-level WHEN clause in trg_students_status_cascade so PL/SQL execution is skipped unless an active student's status actually changes.
* **Centralized Error Handling & Cursors:** Practiced routing all trigger exceptions through trg_support_pkg.raise_error with RAISE_APPLICATION_ERROR, managing trigger states safely with ALTER TRIGGER outside transactional scripts, and combining explicit and parameterized cursors in report_pkg.audit_report.



```