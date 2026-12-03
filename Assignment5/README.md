#Assignment 5 (Project): Registrar Module 2.0 – Packages 

* **University:** Adventist University of Central Africa (AUCA)
* **Department:** Information Technology
* **Course:** INSY 8311 – Database Development with PL/SQL
* **Assignment:** : Registrar Module 2.0 – Packages
* **Student Name:** Jean D'Amour NDAGIJIMANA
* **Student ID:** 20251SEN017
* **Submission Deadline:** December 3, 2026

---

## 1. Project Overview
Assignment 5 (Registrar Module 2.0 – Packages) refactors the standalone Assignment 4 Registrar routines into a modular, maintainable PL/SQL package architecture built on the existing XEPDB1 schema. The redesign prepares the module for broader institutional use—including Finance Office tuition statements—by centralizing fixed business rules, hiding internal helper logic, and supporting overloaded enrollment and lookup operations. Across six structured phases (Phases 0–5), the project validates all ten registrar business rules (R1–R10), verifies session-level state tracking, and safely retires obsolete standalone database objects.

---

## 2. Project Objectives
The core objectives of this implementation include:
* **Centralize Fixed Business Rules:** Define all grade boundaries, score limits, rounding increments, GPA parameters, tuition rates (RWF 150,000 per credit), status literals, and log action names once inside reg_constants_pkg.
* **Enforce Encapsulation:** Separate public specifications from private bodies so internal helpers (can_enroll and log_action) and session state variables cannot be invoked or altered directly by external callers.
* **Provide Overloaded Interfaces:** Enable staff and callers to enroll students (enroll_student), resolve names (student_name), and check capacity (seats_left) using either numeric IDs or string codes without duplicating logic.
* **Standardize Reporting & Tuition Statements:**Implement query-safe utility functions and cursor-based reporting procedures (tuition_for_student, tuition_for_credits, student_transcript, and course_report) that match SQL baseline results.
* **Verify Integrity & Clean Up Legacy Objects:**: Prove compliance with rules R1–R10 (including caller-controlled transactions with no COMMIT/ROLLBACK inside packages) via single-transaction integration tests (P1–P15) and safely drop retired Assignment 4 standalone routines after dependency checks.

---

## 3. How the Four Packages Depend on Each Other
The Registrar Module 2.0 follows a strict layered dependency hierarchy so lower-level packages never depend on higher-level packages (preventing circular dependencies) and compile cleanly in numerical script order:
* **reg_constants_pkg (Base Foundation — Zero Package Dependencies):**Does not depend on any other user package or table. Every fixed value (25, 150000, 0.5, 3.0, letter-grade cutoffs, status names, and log action strings) is declared once here with a c_ prefix.
* **reg_util_pkg depends on reg_constants_pkg:** References reg_constants_pkg for letter-grade thresholds (letter_grade), the 0.5 rounding step (round_score), and the 'Active' status value (seats_left). It has no dependency on registrar_pkg or report_pkg, allowing its functions to remain pure and SQL-callable.
* **registrar_pkg depends on reg_constants_pkg and reg_util_pkg:** References reg_constants_pkg for score bounds (0–100), GPA divisor (25), max GPA (4.00), 500-level GPA requirement (3.0), status values, and log action names ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'), it also Calls reg_util_pkg.seats_left inside private can_enroll, reg_util_pkg.student_name to build confirmation messages, and reg_util_pkg.round_score / reg_util_pkg.letter_grade inside record_score.
* **report_pkg depends on reg_constants_pkg and reg_util_pkg:**References reg_constants_pkg for the tuition rate per credit (150,000) and 'Active' enrollment status, it also calls reg_util_pkg.format_rwf in student_transcript, and reg_util_pkg.seats_left plus reg_util_pkg.letter_grade in course_report.
* **Note:** On independence between registrar_pkg and report_pkg: Neither depends on the other, so administrative changes to reporting layouts do not affect core enrollment transactions, and vice versa.

---

## 4. Public and Private Elements (and Justification)

##4.1 reg_constants_pkg(Public and Private Elements)

* **Public elements:** Aroll_rejected, c_log_score, c_log_score_rejected,ll c_-prefixed constants (c_grade_a, c_grade_b, c_grade_c, c_grade_d, c_pass_mark, c_min_score, c_max_score, c_round_step, c_gpa_divisor, c_max_gpa, c_min_gpa_500, c_tuition_per_credit, c_status_active, c_log_enroll, c_log_enroll_rejected, c_log_sc c_log_gpa_update)
* **Private elements:** None (Specification-only package; no package body)
* **Justification:** Constants must be publicly accessible across reg_util_pkg, registrar_pkg, report_pkg, and verification queries so no literal values are repeated anywhere in the module.

##4.2.reg_util_pkg(Public and Private Elements)

* **Public elements:** Functions: letter_grade(p_score), round_score(p_score), student_name(p_student_id), student_name(p_first_name, p_last_name), seats_left(p_course_id), seats_left(p_course_code), format_rwf(p_amount)
* **Private elements:** None 
* **Justification:** All routines are side-effect-free utility functions designed to be called directly inside SQL SELECT queries as well as by registrar_pkg and report_pkg.

##4.3.registrar_pkg(Public and Private Elements)

* **Public elements:** Procedures: enroll_student(p_student_id, p_course_id, p_message), enroll_student(p_student_id, p_course_code, p_message), record_score(p_enrollment_id, p_score, p_message), recalculate_gpa(p_student_id, p_old_gpa, p_new_gpa), print_session_summary, reset_session
* **Private elements:** Functions/Procedures: can_enroll(p_student_id, p_course_id), log_action(...),Variables: v_enrolled_cnt, v_rejected_cnt, v_scores_saved_cnt, v_scores_rejected_cnt, v_gpa_updated_cnt, v_session_start, v_current_semester.
* **Justification:** can_enroll is an internal eligibility helper; hiding it enforces that eligibility checks only run as part of controlled enrollment,log_action is hidden so external callers cannot insert arbitrary or forged audit entries into REGISTRAR_LOG without performing a valid business action, Session counters and v_session_start are private so external scripts cannot manually corrupt session metrics outside of enroll_student, record_score, recalculate_gpa, or reset_session and v_current_semester is managed internally by the package initialization block.

##4.4.report_pkg(Public and Private Elements)

* **Public elements:** Functions: tuition_for_student(p_student_id), tuition_for_credits(p_credits),Procedures: student_transcript(p_student_id), course_report(p_department DEFAULT NULL).
* **Private elements:** None
* **Justification:**Tuition functions are public so the Finance Office and SQL SELECT queries can compute tuition directly; reporting procedures are public so staff can generate transcripts and course distribution reports on demand.

##4.5.Architectural Benefits of Separating Specification and Body

* **Information Hiding & Data Integrity:** Callers only see the approved public API in the specification and cannot tamper with internal variables or helper routines in the body.
* **Compile-Time Stability:** Internal optimizations or bug fixes inside a package body can be recompiled (ALTER PACKAGE ... COMPILE BODY) without invalidating dependent packages or external scripts, provided the specification remains unchanged.



---

## 5.README Questions and their Answers,Implementation and Design Decisions.

## 5.1. Phase 0: Setup and SQL Baseline

* **Implementation:**01_setup_and_baseline.sql checks USER_TABLES and USER_SEQUENCES inside a PL/SQL block and uses EXECUTE IMMEDIATE to create REGISTRAR_LOG and REGISTRAR_LOG_SEQ only when they are missing. It also executes the three baseline queries: tuition for students 1001–1010 (150,000 RWF per active credit, showing 0 when there are no enrollments), Computer Science course grade distribution derived via CASE from scores rather than stored letter grades, and standalone FUNCTION and PROCEDURE statuses from USER_OBJECTS.
* **Design decision:** Making table and sequence creation conditional allows the script to run safely both on an existing Assignment 4 database and on a freshly installed lab schema without raising duplicate-object errors[cite: 3, 4]. Using LEFT JOIN with conditional CASE expressions ensures students with zero active enrollments still appear with 0 credits and 0 tuition, and computing grades from raw scores provides a trustworthy baseline for comparison against reg_util_pkg.letter_grade in Phase 4.

## 5.2.Phase 1: reg_constants_pkg

* **Implementation:**02_reg_constants_pkg.sql creates a package specification-only named reg_constants_pkg that declares every fixed module value as a CONSTANT starting with c_. These include letter-grade lower bounds (A, B, C, D), pass mark, score range (0 and 100) and rounding step (0.5), GPA divisor (25), maximum GPA (4), 500-level minimum GPA (3.0), tuition per credit (150,000), status values ('Active'), and the five log action names ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE').
* **Design decision:** Centralizing all rule literals in reg_constants_pkg enforces the ground rule that reg_util_pkg, registrar_pkg, and report_pkg never hardcode business rule numbers or status strings directly. Naming every constant with the c_ prefix makes constant references immediately recognizable across package bodies and prevents accidental variable shadowing.

## 5.2.1.README question 1
* **Why this package has no body:** A package specification containing exclusively constants and type declarations (without cursors or subprograms) does not require a package body because it defines no executable code or private state.
* **Recompilation impact if tuition changes:**If the tuition rate constant changes next year, only reg_constants_pkg specification needs to be recompiled. Because PL/SQL packages isolate implementation details, dependent packages (report_pkg) store references rather than hardcoded values, meaning dependent package bodies become INVALID only upon direct execution or can be recompiled lazily, avoiding cascading recompilations across the entire schema.

## 5.3.Phase 2: reg_util_pkg, Shared Functions and Overloading

* **Implementation:**03_reg_util_pkg.sql implements reg_util_pkg with query-safe functions (letter_grade, round_score, student_name overloaded by student ID vs. trimmed proper-cased first/last name, seats_left overloaded by course_id vs. course_code, and format_rwf) and verifies them in a single SELECT query against real rows without modifying data. The VARCHAR2 overload of seats_left resolves the course and calls the NUMBER overload (seats_left(p_course_id)) instead of duplicating seat math.
* **Design decision:**Oracle distinguishes overloaded routines at compile time by parameter count, parameter order, and argument data types; two versions taking a single NUMBER parameter cannot be overloaded because their signatures would be ambiguous. Delegating seats_left(p_course_code) to seats_left(p_course_id) avoids duplicate business logic and keeps seat-availability calculation in one place.


## 5.4.Phase 3:  registrar_pkg, Private Routines, State and Initialization 
* **Implementation:**04_registrar_pkg.sql exposes the exact public procedures (enroll_student overloaded for p_course_id and p_course_code, record_score, recalculate_gpa, print_session_summary, and reset_session) while keeping can_enroll and log_action private in the package body. The p_course_code version of enroll_student resolves course_id (returning 'COURSE NOT FOUND' if absent) and delegates to the p_course_id version, while private session variables track counters, SYSTIMESTAMP start time, and current semester initialized from COURSES (registrar_pkg loaded for [semester])
* **Design decision:** can_enroll evaluates eligibility rules in the required order ('STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW', or 'OK') so rejections report the first applicable rule consistently. Keeping can_enroll, log_action, and session counters private enforces encapsulation and ensures no package routine executes COMMIT or ROLLBACK.

## 5.4.1.README question 2
* **When the initialization section runs:** The initialization section (the BEGIN ... END; block at the bottom of registrar_pkg body) executes exactly once the first time any element of registrar_pkg is referenced in a database session.
* **Observation across sessions:**When called a second time in the same session, the initialization block does not re-run, and private package variables (such session counters and g_session_start) retain their values. When called in a new database session, package memory is freshly instantiated, re-running the initialization section and resetting session counters back to zero.

## 5.5.Phase 4: report_pkg, Reports and Tuition 

* **Implementation:**05_report_pkg.sql implements tuition_for_credits (using the tuition rate constant from reg_constants_pkg) and tuition_for_student (summing active enrollment credits and calling tuition_for_credits) for comparison against the Phase 0 tuition baseline. It also implements student_transcript using a cursor FOR loop with reg_util_pkg.format_rwf, and course_report using an explicit outer cursor (OPEN, FETCH, CLOSE) with a parameterized inner cursor, reg_util_pkg.seats_left, and reg_util_pkg.letter_grade.
* **Design decision:** Having tuition_for_student delegate to tuition_for_credits prevents duplicating tuition calculation logic and keeps the rate governed by reg_constants_pkg. Using a cursor FOR loop for student_transcript simplifies sequential row printing, while an explicit outer cursor and parameterized inner cursor in course_report give clear control over nested course and enrollment iteration.

## 5.6.Phase 5: report_pkg, Reports and Tuition 

* **Implementation:**06_integration_test.sql runs P1–P15 inside a single transaction after setting up test conditions via SQL queries (no hardcoded dynamic IDs), prints session summaries, and executes ROLLBACK to verify ENROLLMENTS returns to 75 rows with no test rows remaining in REGISTRAR_LOG. 07_package_management.sql lists the four packages' specs and bodies from USER_OBJECTS with source line counts from USER_SOURCE, checks USER_DEPENDENCIES, runs ALTER PACKAGE registrar_pkg COMPILE BODY and confirms VALID status, verifies no package depends on old Assignment 4 standalone routines, drops them, and queries USER_OBJECTS again.
* **Design decision:**Wrapping P1–P15 in a single transaction with a final ROLLBACK tests business rules and logging thoroughly while leaving database data in a clean state for subsequent runs. Checking USER_DEPENDENCIES before dropping standalone Assignment 4 functions and procedures prevents accidental breakage of dependent objects.

## 5.6.1.Phase 5.1: 06_integration_test

#5.6.1.1.README question 3
* **Why counters did or did not change:** The session counters (g_enrolled_count, g_rejected_count, etc.) did not go back to zero after ROLLBACK. Package state variables reside in server session memory (PGA/SGA), whereas ROLLBACK undoes transactional database changes on tables (ENROLLMENTS, STUDENTS). PL/SQL package variables are independent of database transactions.


## 5.6.2.Phase 5.2: 07_package_management

## 5.6.2.1.README question 4
* **Why changing a package body does not force dependent objects to recompile:** Changing a package body alters internal implementation without modifying the public interface (signatures, parameter types, or routine names). Dependent objects depend exclusively on the package specification. Changing the specification alters the public contract, forcing Oracle to mark all dependent objects as INVALID and require recompilation



---
## 6: Challenges Encountered and Lessons Learned.

## 6.1.challenges encountered

* **Coordinating Package Dependencies and Compilation Order:** Building reg_constants_pkg, reg_util_pkg, registrar_pkg, and report_pkg required compiling them in dependency order and ensuring that utility functions called from SQL (SELECT statements) did not modify database state or violate PRAGMA / purity rules. Verifying exact parameter names, types, and modes across overloaded and public routines helped prevent compilation and signature mismatches.
* **Enforcing Encapsulation, Central Constants, and Transaction Boundaries:** Moving internal validation (can_enroll) and logging (log_action) into the registrar_pkg body—while replacing repeated literals (25, 150000, status strings, and log actions) with reg_constants_pkg constants and keeping all COMMIT/ROLLBACK statements outside the packages—required careful checking of every branch and error path. Testing P1–P15 inside a single transaction and confirming clean state after ROLLBACK also required checking exact query IDs and DBMS_OUTPUT results.

## 6.2.Lessons learned

* **Package specifications and bodies:** Separating the specification (public interface) from the body (implementation) keeps caller signatures stable while allowing internal logic to evolve cleanly. A specification-only package such as reg_constants_pkg works well when only shared constants are exposed without executable bodies.
* **Public and private elements:** Exposing only required routines in the package specification while keeping internal helpers (can_enroll, log_action) and state variables private in the body prevents external callers from bypassing business rules or internal logging.
* **Constants (reg_constants_pkg):** Centralizing rule thresholds, grade boundaries, GPA parameters, tuition rates, status values, and log action names with the c_ prefix eliminates scattered magic numbers and makes rule updates consistent across reg_util_pkg, registrar_pkg, and report_pkg.
* **Function overloading:** Oracle resolves overloaded routines such as student_name and seats_left using parameter count, order, and data types, allowing one routine name (like seats_left by ID vs. by course code) to delegate cleanly to shared logic without duplicating calculations.
* **Package state and initialization:** Package-level variables persist across calls within a session, and the initialization section runs once on first reference in a session to capture SYSTIMESTAMP, load the semester from COURSES, and print the startup message. Session counters track activity in memory and are unaffected by SQL transaction ROLLBACK unless explicitly reset with reset_session.
* **Cursors (cursor FOR loops vs. explicit/parameterized cursors):** Cursor FOR loops simplify straightforward iteration (such as listing a student's enrollments in student_transcript), whereas explicit cursors (OPEN, FETCH, CLOSE) paired with a parameterized inner cursor in course_report give fine-grained control over multi-level report processing.
* **Dependencies and recompilation: ** Inspecting USER_OBJECTS, USER_SOURCE, and USER_DEPENDENCIES clarifies how objects relate, why body-only changes or ALTER PACKAGE ... COMPILE BODY behave differently from specification changes, and how to confirm no package depends on standalone Assignment 4 objects before dropping them.







~END~












