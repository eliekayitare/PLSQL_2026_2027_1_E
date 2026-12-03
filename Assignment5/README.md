Registrar Module 2.0 – PL/SQL Packages (Assignment 5)
Author: Senga Samuel Beni
Student ID: 24002
Course: INSY 8311 – Database Development with PL/SQL
Institution: Adventist University of Central Africa (AUCA)

1. Project Overview

In this project, I refactored the standalone PL/SQL functions and procedures from Assignment 4 into Registrar Module 2.0, a modular four-package architecture built on the Oracle XEPDB1 schema (STUDENTS, COURSES, ENROLLMENTS, DEPARTMENTS, and REGISTRAR_LOG). All fixed business values were centralized in reg_constants_pkg, pure SQL-callable helper functions and overloaded lookups were placed in reg_util_pkg, core enrollment, scoring, GPA recalculation, session counters, and private validation/logging routines were encapsulated in registrar_pkg, and tuition calculations plus cursor-based academic reports were implemented in report_pkg. Finally, I verified all business rules (R1–R10) using an uncommitted integration test transaction with ROLLBACK and retired the legacy standalone routines safely.


2. Package Dependencies & Architecture

•	reg_constants_pkg (Specification Only): Root dependency defining all fixed thresholds, grade boundaries, status strings ('Active'), tuition rate (150,000 RWF), and audit log action codes.
•	reg_util_pkg: Depends on reg_constants_pkg. Exposes pure SQL-callable functions (letter_grade, round_score, overloaded student_name, overloaded seats_left, and format_rwf).
•	registrar_pkg: Depends on reg_constants_pkg and reg_util_pkg. Exposes enroll_student (overloaded by course_id and course_code), record_score, recalculate_gpa, print_session_summary, and reset_session.
•	report_pkg: Depends on reg_constants_pkg and reg_util_pkg. Exposes tuition_for_credits, tuition_for_student, student_transcript, and course_report.
•	log_action private prevents forged audit records in REGISTRAR_LOG, and keeping the counters private ensures session statistics can only be incremented through controlled public procedures.

3. Questions & Answers

(Phase 1 – reg_constants_pkg)

Question 1: Explain why this package has no body, and what would have to be recompiled if the tuition rate changed next year.

•	Why it has no body: reg_constants_pkg contains only CONSTANT declarations in its specification and declares no functions or procedures that require executable implementation code. In Oracle PL/SQL, a package body is optional when the specification has no subprograms to implement.
•	What must be recompiled if c_tuition_per_credit changes: Modifying c_tuition_per_credit alters the specification of reg_constants_pkg. Oracle automatically marks dependent objects that reference reg_constants_pkg as INVALID—specifically reg_util_pkg, registrar_pkg, and report_pkg—so those dependent packages must be recompiled (either automatically on next call or explicitly via ALTER PACKAGE ... COMPILE). None of the business logic inside report_pkg has to be edited because the rate is read from the constant.


(Phase 3 – registrar_pkg Initialization)

Question 2: Explain when the initialization section runs, and what you observed when you called the package a second time in the same session and then again in a new session.

•	When it runs: The initialization section (BEGIN ... END registrar_pkg;) at the bottom of the package body executes automatically once per database session, the very first time any subprogram in registrar_pkg is referenced in that session.
•	First call in a session: Oracle loaded registrar_pkg into session memory, recorded g_session_start := SYSTIMESTAMP, queried Fall 2024 from COURSES into g_current_semester, and printed 'registrar_pkg loaded for Fall 2024'.
•	Second call in the same session: Calling registrar_pkg again did not re-run the initialization section or re-print 'registrar_pkg loaded for Fall 2024'; it preserved the existing g_session_start timestamp and accumulated session counters.
•	New session: Opening a fresh worksheet/database connection started a new session state, causing the initialization block to run again and print 'registrar_pkg loaded for Fall 2024' on the first call.

(Phase 5 – Session Counters After ROLLBACK)

Question 3: After the ROLLBACK, run print_session_summary again (before reset_session). Explain why the counters did or did not go back to their earlier values.

•	Observation: After executing ROLLBACK, print_session_summary still displayed the incremented session counters (Enrolled : 1) rather than rolling them back to 0.
•	Explanation: ROLLBACK only undoes uncommitted SQL DML changes made to database tables (ENROLLMENTS and REGISTRAR_LOG). PL/SQL package variables are stored in the user session's private PGA (Program Global Area) memory rather than in transactional database blocks, so ROLLBACK does not revert in-memory package state—only calling registrar_pkg.reset_session or closing the database session resets the counters.


(Phase 5 – Package Body vs. Specification Recompilation)

Question 4: Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.

•	Specification as public contract: Dependent callers compile against a package's specification, which defines its public interface (routine names, parameter types/modes, and return types).
•	Changing the package body: When only the package body is modified or recompiled (ALTER PACKAGE registrar_pkg COMPILE BODY), the public interface in the specification remains unchanged, so Oracle keeps all dependent callers VALID without requiring recompilation.
•	Changing the package specification: Modifying the package specification changes its signature/timestamp and can alter public declarations, forcing Oracle to invalidate dependent objects so they re-verify compatibility against the updated specification.

5. Lessons Learned & Challenges Faced

•	Separating Pure Functions from DML: Keeping reg_util_pkg and the tuition functions in report_pkg free of DML and transaction control (COMMIT/ROLLBACK) allowed them to be called directly inside SQL SELECT queries.
•	SQL vs. PL/SQL Scope for Package Constants: While testing reg_util_pkg, I observed that Oracle SQL SELECT statements cannot directly reference PL/SQL package constants (raising ORA-06553: PLS-221), whereas packaged functions like report_pkg.tuition_for_credits can be called directly in SQL.
•	Safe Integration Testing: Running the integration test suite inside a single transaction ending with ROLLBACK made it possible to verify enrollments, rejections, score rounding, GPA updates, and audit logs without permanently modifying the baseline dataset.

