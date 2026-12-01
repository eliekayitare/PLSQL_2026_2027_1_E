--------------------------------------------------------------------------------+
Assignment 5: Registrar Module 2.0 – Packages                                   |
Course: Database Development with PL/SQL                                        |
Institution: Adventist University of Central Africa (AUCA)                      |
Author:  Charles IRADUKUNDA                                                     | 
Student ID:  20252SEN115                                                        |
                                                                                |
--------------------------------------------------------------------------------+

1. How the Four Packages Depend on Each Other

Dependencies ('07_package_management.sql' – Query 2): Querying 'USER_DEPENDENCIES' for 'REG_CONSTANTS_PKG' and 'REG_UTIL_PKG' (excluding self-references) confirms a layered architecture:

text

  reg_constants_pkg  (Base specification: shared constants only)
         ▲
         │
   reg_util_pkg      (Pure helper & formatting functions)
      ▲     ▲
      │     │
      │     └──────────────┐
  registrar_pkg        report_pkg
  (Core DML & state)   (Tuition & cursor reports)

  
Execution Order & Rationale:

  1. 01_setup_and_baseline.sql
 (Phase 0) — Ensures `REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist before registrar_pkg compiles against them, and captures SQL baseline outputs.

  2. 02_reg_constants_pkg.sql (Phase 1) — Creates the base constants specification with zero dependencies.

  3. 03_reg_util_pkg.sql (Phase 2) — Compiles utility functions that depend on reg_constants_pkg.

  4. 04_registrar_pkg.sql (Phase 3) & 05_report_pkg.sql (Phase 4) — Compile business logic and reporting packages that depend on both reg_constants_pkg and reg_util_pkg.

  5. 06_integration_test.sql & 07_package_management.sql (Phase 5) — Runs integration tests (P1 – P15), verifies dependencies, and drops legacy Assignment 4 standalone routines.

---------------------------------------------------------------------------------------------------------------------------

 2. Public and Private Elements

 Public Elements (Package Specifications)
	reg_constants_pkg: Exposes all shared rule constants (c_*`) so grade bounds, rounding step, GPA divisors, tuition 	rate, active status, and log action names are defined in one central location.

	reg_util_pkg:Exposes pure, SQL-callable helper functions (letter_grade, round_score, student_name overloads, 	seats_left overloads, and format_rwf) needed by both other packages and SQL "SELECT" queries.

	registrar_pkg: Exposes the operational interface (enroll_student overloads, record_score, recalculate_gpa, 	print_session_summary, and reset_session) required by staff and integration tests.

	report_pkg: Exposes "tuition_for_student", "tuition_for_credits", "student_transcript", and "course_report" for 	Finance Office billing queries and Registrar reporting.

 Private Elements in "registrar_pkg" & Why They Are Hidden

	"can_enroll" (function): Hidden in the package body so external callers cannot bypass eligibility rules (R1 – R4) 	or run checks outside "enroll_student".

	"log_action (procedure): Hidden so audit rows in "REGISTRAR_LOG" (R8) can only be written through validated 	business operations rather than arbitrary external inserts.

	Session State Variables ("g_session_start", "g_current_semester", and the five activity counters): Kept private so 	external programs cannot tamper with or overwrite session metrics directly; callers can only view them via 	"print_session_summary" or clear them via "reset_session".

Why the Other Three Packages Have No Private Elements

--> "reg_constants_pkg" is a specification-only package containing only public constants and no package body.
--> "reg_util_pkg" and "report_pkg" consist entirely of stateless utility functions and reports meant to be called directly 	by external users and SQL queries, with no internal helper routines or session state to conceal.

---

3. Answers to README Questions

	Question 1 (Phase 1 – Why "reg_constants_pkg" has no body & impact of changing tuition rate):  

  "reg_constants_pkg" only declares constants in its specification and contains no executable subprograms or private variables, so no package body is needed. If `c_tuition_per_credit` changes next year and the "reg_constants_pkg" 

specification is recompiled, Oracle marks all dependent packages ("reg_util_pkg", "registrar_pkg", and "report_pkg") as "INVALID". Those dependent packages must be recompiled (manually or automatically on next invocation) and verified as "VALID" in "USER_OBJECTS" so they pick up the updated constant.

	Question 2 (Phase 3 – Initialization block behavior across calls and sessions):
  
  The initialization section of "registrar_pkg" runs automatically once per database session upon the very first reference to any element in the package, recording "g_session_start", loading "g_current_semester", and printing the load message. Calling "registrar_pkg" a second time in the same session does not re-run the initialization block and preserves the existing session counters; opening a new database session initializes a fresh package state and runs the initialization block again.

	
	Question 3 (Phase 5 – Session counters after "ROLLBACK"):
  
  After running "ROLLBACK" in "06_integration_test.sql", calling "print_session_summary" before "reset_session" showed that the counters did not revert to their earlier values. 
SQL "ROLLBACK" undoes uncommitted DML changes on database tables ("ENROLLMENTS", "STUDENTS", "REGISTRAR_LOG"), whereas PL/SQL package variables reside in private session memory (PGA/UGA) and are unaffected by transaction rollbacks until "reset_session" is called or the session ends.


	Question 4 (Phase 5.2 – Recompiling a package body vs. specification): 
 
  Recompiling only a package body (ALTER PACKAGE registrar_pkg COMPILE BODY) keeps the public specification interface unchanged, so dependent callers remain `VALID` and do not require recompilation. Modifying and recompiling a package specification (such as changing constant definitions or routine signatures in "reg_constants_pkg") alters the public contract that callers compile against, causing Oracle to invalidate dependent objects until they are recompiled.

---------------------------------------------------------------------------------------------------------------------------

 4. Design Decisions

	Unprescribed Constants & Grade Derivation:Set "c_pass_mark" to '60' to align with the D/F grade boundary in Rule 'R6', defined "c_upper_level_code" as '5' to identify 500-level courses for Rule "R4", and computed grade distributions in "report_pkg.course_report" dynamically from "e.score" via "reg_util_pkg.letter_grade" rather than relying on stored grade strings.

	Why "can_enroll" Returns 'VARCHAR2': Returning 'VARCHAR2' allows 'can_enroll' to return 'OK' or the exact first failing rule message ('STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL', or 'GPA TOO LOW'), whereas a 'BOOLEAN' only expresses 'TRUE'/'FALSE'/'NULL' and cannot be used directly in SQL queries.

---------------------------------------------------------------------------------------------------------------------------

 5. Testing and Verification

	Per-Phase Checks:

  Phase 0: Created/verified 'REGISTRAR_LOG' and 'REGISTRAR_LOG_SEQ' idempotently and captured baseline tuition, grade  distribution, and standalone object counts.

  	Phases 1–2: Compiled 'reg_constants_pkg' and 'reg_util_pkg' cleanly and verified all seven 'reg_util_pkg' functions  inside a single SQL "SELECT" query.

  	Phase 3: Compiled 'registrar_pkg' and verified enrollment, score rounding, GPA recalculation, and session  initialization/counters.

  	Phase 4: Compiled 'report_pkg' and verified 'tuition_for_student', 'student_transcript', and 'course_report'.


	Phase 5: Executed integration tests 'P1'–'P15' in a single transaction with 'ROLLBACK' ('06_integration_test.sql')  and verified dependencies, body recompilation, and cleanup of standalone Assignment 4 objects ('07_package_management.sql').

	Cross-Checks That Agreed:

"report_pkg.tuition_for_student" for students '1001'–'1010' matched Phase 0 Baseline 1, "report_pkg.course_report('Computer Science')" matched Phase 0 Baseline 2, and 'P1'–'P15' confirmed 75 enrollments and zero test log rows after 'ROLLBACK'.

---------------------------------------------------------------------------------------------------------------------------

 6. Lessons Learned & Challenges Faced

	Lessons Learned
> Follow strict dependency order when deploying layered packages ('constants' → 'util' → 'registrar' & 'report' and keep setup scripts idempotent. 

> Enforce Rule `R9` strictly by omitting 'COMMIT' and 'ROLLBACK' inside packages so callers control transaction boundaries.

> Separate database transaction state (table rows undone by 'ROLLBACK') from PL/SQL session state (package variables retained in memory until reset).

	Challenges Faced
		
	Schema Column Alignment & Cleanup: Verified exact column names ('REGISTRAR_LOG.MESSAGE', 'ENROLLMENTS.GRADE') before compiling 'registrar_pkg', and checked 'USER_DEPENDENCIES' before safely dropping legacy Assignment 4 standalone functions and procedures.

	Session State Reset After Recompilation ('ORA-04068'): Re-initialized session state in SQL Developer after recompiling stateful packages during testing.

	Date Handling: Used relative 'SYSDATE' and 'SYSTIMESTAMP' values alongside 'ROLLBACK' isolation rather than hardcoding test dates.
