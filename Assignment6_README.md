
Assignment 6 – Guarding the Registrar Data (Triggers)

Course: INSY 8311 – Database Development with PL/SQL
Student: IRADUKUNDA Charles | ID: 20252SEN115


1. Execution Order

Run the scripts sequentially (01 to 07) as LECTURER on XEPDB1 (using F5 in SQL Developer).
 Prerequisite packages from Assignment 5 (reg_constants_pkg, reg_util_pkg, report_pkg) must already be compiled.

Script	                         Phase	                   Purpose

01_setup_and_baseline.sql	 0	Dynamically creates ENROLLMENT_AUDIT (matching ENROLLMENTS column types) and                                                ENROLLMENT_AUDIT_SEQ, plus runs 3 baseline queries.
02_trg_support_pkg.sql        	 1	Creates trg_support_pkg (error constants, raise_error, maintenance mode flag) and                                           runs verification tests.
03_validation_triggers.sql	 2	Creates 4 BEFORE row-level triggers enforcing R1, R2, R3, R5, R6, R9, and R11.

04_audit_cascade_triggers.sql	 3	Creates audit, cascade, capacity, and maintenance triggers (R4, R7, R8, R10) plus                                            the Question 1 mutating-table demo.
05_report_pkg_audit.sql	         4	Re-creates report_pkg adding audit_report with nested cursors.

06_go_live_test.sql	         5	Executes Go-Live tests G1–G18 in a single transaction, prints the audit report, and                                         executes ROLLBACK.

07_trigger_management.sql	 5	Lists USER_TRIGGERS, tests disable/enable behavior on trg_enrollments_audit,                                         verifies object validity, and re-runs baseline queries.


2. Phase 0 Baseline Results


Baseline Query	    Rows Returned	                    Notes

Grade mismatches	  13	           e.g., Enrollment 2 had score 88, stored grade A, expected B.
Courses over capacity     0	           No course exceeded max_students.
Formatting issues	  0	           All student names and emails already matched expected casing.



3. Trigger Architecture & Firing Order



Trigger	                        Table	         Timing / Level	                      Event(s)	                 Rules

trg_students_validate	        STUDENTS	    BEFORE / Row	           INSERT OR UPDATE              R1
trg_students_status_cascade	STUDENTS	AFTER / Row (WHEN)	UPDATE OF status	                 R8
trg_enrollments_maintenance	ENROLLMENTS	BEFORE / Statement	INSERT OR UPDATE OR DELETE      	R10
trg_enrollments_before_insert	ENROLLMENTS	BEFORE / Row	          INSERT	                      R2, R3, R11
trg_enrollments_score	        ENROLLMENTS	BEFORE / Row	       INSERT OR UPDATE OF score, grade  	R5, R6
trg_enrollments_audit	        ENROLLMENTS	AFTER / Row	        INSERT OR UPDATE OR DELETE               R7
trg_enrollments_capacity	ENROLLMENTS	AFTER / Statement	INSERT OR UPDATE OF status	         R4
trg_courses_protect	        COURSES	        BEFORE / Row	        DELETE OR UPDATE OF max_studen           R9


	Firing Sequence on INSERT INTO ENROLLMENTS

1. trg_enrollments_maintenance (BEFORE STATEMENT): Aborts immediately (-20108) if maintenance mode is active.

2. trg_enrollments_before_insert (BEFORE ROW): Defaults date/status (R2), verifies active student status (R3), and enforces GPA ≥ 3.0 for 500-level courses (R11).

3. trg_enrollments_score (BEFORE ROW, FOLLOWS trg_enrollments_before_insert): Validates score range (0–100), rounds to 0.5, and computes the letter grade (R5).

4. DML & Constraint Check: Row is written and PK/FK/UK constraints are validated.

5. trg_enrollments_audit (AFTER ROW): Logs the 'I' action into ENROLLMENT_AUDIT (R7).

6. trg_enrollments_capacity (AFTER STATEMENT): Verifies no course exceeds max_students (R4); if full, raises -20103 and rolls back the entire statement (including the audit row).

	Key Design Decisions

• Dynamic Audit Schema: Script 01 queries USER_TAB_COLUMNS and uses EXECUTE IMMEDIATE so ENROLLMENT_AUDIT automatically matches ENROLLMENTS column types.

• Centralized Constants & Errors: All errors route through trg_support_pkg.raise_error using package constants; status strings come from reg_constants_pkg and trg_support_pkg (except the SQL WHEN clause in trg_students_status_cascade, which requires a literal).

• Session-Scoped Maintenance Mode: g_maintenance_mode is a private package body variable initialized to FALSE, modifiable only via set_maintenance_mode.

• Cascade Chain (R8): Updating a student from 'Active' cascades an UPDATE to ENROLLMENTS ('Dropped'), automatically triggering maintenance, audit (status Active -> Dropped), and capacity checks (verified in G7 on enrollment 59).


	4. Required Questions


	Question 1: Capacity Check in a Row-Level Trigger

Testing R4 inside a BEFORE INSERT row trigger (trg_q1_capacity_row_demo) using INSERT INTO enrollments ... SELECT ... raised:

ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_Q1_CAPACITY_ROW_DEMO", line 5
ORA-04088: error during execution of trigger 'LECTURER.TRG_Q1_CAPACITY_ROW_DEMO'

Use code with caution.

(Attach screenshot of ORA-04091 output here)
• Meaning: During a multi-row DML statement, ENROLLMENTS is mid-modification ("mutating"). Reading it inside a row-level trigger produces inconsistent intermediate counts, so Oracle blocks the query with ORA-04091.

• Solution: trg_enrollments_capacity runs AFTER ... STATEMENT, firing once after all rows are written and the table is stable, allowing a single GROUP BY / HAVING query to validate capacity and roll back the full statement on violation.



	Question 2: Why ALTER TRIGGER is Kept Out of 06_go_live_test.sql



ALTER TRIGGER is a DDL command that executes an implicit COMMIT before and after running. Placing it inside 06_go_live_test.sql would permanently commit intermediate test records (such as the G2 student and G5 enrollment), breaking the final ROLLBACK check in G18. Isolating trigger management in 07_trigger_management.sql keeps the Go-Live test strictly transactional.


	Question 3: Redundant Checks in registrar_pkg

registrar_pkg.can_enroll (from Assignment 5) checks active student status (R3), course capacity (R4), and 500-level GPA requirements (R11)—all of which are now enforced at the table level by triggers.

	Decision — Keep them:

• can_enroll returns a clean status message (Rejected: COURSE FULL) via an OUT parameter rather than raising an unhandled exception, preserving the Assignment 5 API contract.
• Keeping the checks allows the package to log rejected enrollment attempts before returning and avoids unnecessary trigger execution for routine application calls.



	5. Challenges & Lessons Learned

• Mutating-Table Boundaries: Seeing ORA-04091 firsthand clarified why row-level triggers must only inspect :NEW/:OLD or parent/child tables, leaving aggregate checks to statement-level triggers.

• Deterministic Trigger Ordering: Using FOLLOWS on trg_enrollments_score ensured validation and defaults in trg_enrollments_before_insert always run first.

• Transaction Control with DDL: Separating DDL trigger management (07) from DML verification (06) prevented accidental commits during automated testing.