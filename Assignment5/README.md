# INSY 8311 - Database Development with PL/SQL
## Assignment 5(Project): Registrar Module 2.0 - Packages

**Student Name:** NIYONKURU Patrick  
**Student ID:** 20251SEN018  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment:** Assignment 5 (Project): Registrar Module 2.0 - (Packages)

### How packages depend on each other
-reg_constants_pkg (Base layer):** Holds shared constants (`c_tuition_per_credit`, grade thresholds, GPA limits, status values, and log action names) and has no dependencies on the other three packages.

-reg_util_pkg(Utility layer):** Depends on `reg_constants_pkg` for grading, rounding, and GPA/rule thresholds while providing shared lookup, formatting, and seat-availability functions.

-registrar_pkg (Core transactional layer):** Depends on `reg_constants_pkg` and `reg_util_pkg` to enforce enrollment/scoring/GPA rules, update tables, manage session state/counters, and write audit entries to `REGISTRAR_LOG`.

-report_pkg(Reporting & billing layer):** Depends on `reg_constants_pkg` and `reg_util_pkg` (and reads course/enrollment/student data) to compute tuition and generate transcripts and department course reports.

## 1. Approach Used

I used the following step-by-step approach to reorganize the standalone functions and procedures from Assignment 4 into four clean, modular PL/SQL packages across all six phases of the project.


###  Understanding the  Database i will use

Firstly, I reviewed the existing tables to check whether the records are clean and accurate before building the module.

The main tables i used are:

- STUDENTS for student information.
- COURSES for course information.
- ENROLLMENTS for students enrolled in courses.
- EMPLOYEES for employee information.
- DEPARTMENTS for department information.
-REGISTRAR_LOG (i created in phase 0) for recording every enrollment,rejection,score,update, and GPA changes.


###1.1 Phase 0: Setup and and SQL Baseline
(01_setup_and_baseline.sql)


In phase 0, I verified the logging objects and ran three baseline SQL queries before creating any packages:

- I Checked USER_TABLES and USER_SEQUENCES so that REGISTRAR_LOG and REGISTRAR_LOG_SEQ were kept intact if they already existed from Assignment 4, or created cleanly if missing.

- i wrote three starting SQL queries


1.Tuition Baseline: Used LEFT JOIN and GROUP BY to calculate total active credits and tuition (at 150,000 RWF per credit) for students 1001 through 1010.

2.Grade Distribution: Used COUNT(CASE WHEN ...) to count grades A through F and ungraded rows for all Computer Science courses.
3.Standalone Objects Check: Queried USER_OBJECTS to list all standalone functions and procedures from Assignment 4 that would later be retired.

### 1.2 Phase 1: reg_constants_pkg.
(02_reg_constants_pkg.sql)

In Phase 1,I created reg_constants_pkg (specification only, no body needed) to store all fixed university numbers and text values in one central place:

Public Elements (in Specification)
-Letter grade limits: c_grade_a_min (90), c_grade_b_min (80), c_grade_c_min (70), c_grade_d_min (60), and c_pass_mark (60).

-Score limits and rounding step: c_score_min (0), c_score_max (100), and c_score_round_step (0.5).

-GPA parameters: c_gpa_divisor (25), c_gpa_max (4.00), and c_min_gpa_500_level (3.00).

-Tuition rate: c_tuition_per_credit (150000).
-Status values: c_status_active ('Active').

-Log action names: c_act_enroll, c_act_enroll_rejected, c_act_score, c_act_score_rejected, and c_act_gpa_update.
Why they are Public: Every other package (reg_util_pkg, registrar_pkg, and report_pkg) needs to read these shared rules and thresholds. Making them public CONSTANT values in the specification ensures every package uses the exact same numbers without hard-coding them, while preventing any caller from changing their values at runtime.

Private Elements:

None (this package has no package body).
Why there are no Private elements: This package only holds shared configuration constants and contains no internal helper code or hidden variables.

Quesion 1: explain why this package has no body, and what would have to be recompiled if the tuition rate changed next year
Answer: reg_constants_pkg only declares public CONSTANT values in its specification and has no procedures or functions to implement. In Oracle PL/SQL, a package without any subprogram declarations or initialization block does not need a package body.

When you edit and recompile a package specification (reg_constants_pkg), Oracle marks every dependent package (reg_util_pkg, registrar_pkg, and report_pkg) as INVALID in USER_OBJECTS. Oracle automatically recompiles them the next time they are called (or you can recompile them manually with ALTER PACKAGE ... COMPILE), and they immediately pick up the new constant value without needing any code edits inside their bodies.


###1.3 Phase 2:Shared Functions and Overloading.
        (03_reg_util_pkg.sql)

In Phase 2, I created reg_util_pkg (specification and body) for pure helper functions that read data without modifying tables:

- Public Elements (in Specification):

- letter_grade(p_score IN NUMBER) RETURN VARCHAR2: Converts a numeric score into a letter grade (A–F) or NULL.
-round_score(p_score IN NUMBER) RETURN NUMBER: Rounds a score to the nearest 0.5 step.

-student_name(p_student_id IN NUMBER) RETURN VARCHAR2 (Overload 1): Looks up and formats a student's full name by ID.

- student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 (Overload 2): Trims and formats first and last names into proper case.

-seats_left(p_course_id IN NUMBER) RETURN NUMBER (Overload 1): Returns remaining active seats by course ID.

-seats_left(p_course_code IN VARCHAR2) RETURN NUMBER (Overload 2): Returns remaining active seats by course code.
- format_rwf(p_amount IN NUMBER) RETURN VARCHAR2: Formats numbers cleanly as 'RWF 1,500,000'.

Why they are Public: All of these functions are read-only, safe formatting and lookup utilities that both other packages (registrar_pkg, report_pkg) and SQL SELECT queries need to call directly. Exposing them publicly makes them reusable across the whole database without risk to data integrity.

Private Elements (in Body):None

Why there are no Private elements: None of the utility functions modify database tables or manage sensitive security logic, and each function is already small and self-contained without needing internal sub-helpers.

Tested all public functions inside a single SQL SELECT query to prove they work directly in SQL.

### 1.4 Phase 3: registrar_pkg,private Routines,state and initialization
(04_registrar_pkg.sql)

In Phase 3,  I created registrar_pkg to handle enrollments, scores, GPAs, and session counters:

- Public Elements (in Specification):
-enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) (Overload 1): Enrolls an eligible student using course ID.

-enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) (Overload 2): Enrolls an eligible student using course code.

-record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2): Validates, rounds, and saves a student's score and letter grade.

-recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER): Recalculates and updates a student's GPA based on graded courses.

-print_session_summary: Displays the session start time and activity counts.

-reset_session: Resets all session activity counters back to 0.
Why they are Public: These six procedures represent the official, controlled actions that registrar staff, applications, and test scripts are allowed to perform. Each public procedure enforces all business rules and automatically records an audit log entry before changing any table data.

Private Elements (Hidden in Body):

Private Subprograms: log_action (inserts audit rows into REGISTRAR_LOG) and can_enroll (checks rules R1–R4 before enrollment).

Private State Variables: g_session_start, g_current_semester, g_cnt_enrolled, g_cnt_enr_rejected, g_cnt_scores_saved, g_cnt_scr_rejected, and g_cnt_gpa_updated, initialized automatically in the package body's one-time BEGIN ... END initialization block.

Why they are Private: log_action is private so external users cannot insert fake or misleading audit records into REGISTRAR_LOG without performing a real registrar action. can_enroll is private because rule checking is an internal step that should only run inside enroll_student—hiding it forces callers to go through the full enrollment workflow. The session counter variables (g_cnt_*) are private so external scripts cannot tamper with or manually overwrite the session statistics except by calling reset_session.

Question 2: explain when the initialization section runs and what you observed when you called the package a second time in the same session and then again in new session.

Answer: When the initialization section runs: The BEGIN ... END initialization block at the bottom of the registrar_pkg body runs only once per user session, right at the moment the package is referenced or called for the very first time in that session. During this first call, it sets g_session_start := SYSTIMESTAMP, loads g_current_semester, and prints "registrar_pkg loaded for Fall 2024".

What I observed on a second call in the same session: When I called registrar_pkg a second time in the same session, the initialization section did not run again—the startup message "registrar_pkg loaded for..." was not printed a second time, g_session_start kept its original timestamp, and the private session counters (g_cnt_enrolled, g_cnt_enr_rejected, etc.) kept their existing values and continued adding up from the previous call.

What I observed in a new session: When I opened a brand-new SQL Developer connection (a new database session) and called registrar_pkg, Oracle created a fresh private memory state for that new session. The initialization section ran again from scratch, printing "registrar_pkg loaded for Fall 2024" with a new g_session_start timestamp and resetting all counters (g_cnt_*) back to 0.


### 1.5 Report_pkg,reports and tuition
(05_report_pkg.sql)

In Phase 4, I created report_pkg for tuition calculations and formatted reports: 

Public Elements (in Specification):

-tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER: Multiplies credit hours by reg_constants_pkg.c_tuition_per_credit (150,000 RWF).

-tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER: Calculates total tuition for a student's Active enrollments.

-student_transcript(p_student_id IN NUMBER): Prints a formatted student transcript with grades, GPA, active credits, and total tuition.

-course_report(p_department IN VARCHAR2 DEFAULT NULL): Uses an explicit outer cursor (OPEN, FETCH, CLOSE) and a parameterized inner cursor to print seats left and grade counts (A–F) by department.

Why they are Public: Administrators, billing queries, and SQL reports need direct access to tuition functions (inside SELECT statements) and reporting procedures to view student transcripts and department course performance.

Private Elements (in Body):None
Why there are no Private elements: report_pkg is purely a read-only reporting and billing package that relies on reg_constants_pkg and reg_util_pkg for its calculations, so it does not hold private state or sensitive write operations.
### 1.6 Phase 5: Integration Test and Package Management
    06_integration_test.sql
    07_package_management.sql
    
06_integration_test.sql: Ran tests P1 through P15 in a single transaction, testing overloaded enrollment calls, score rounding, GPA updates, tuition calculations, session summary counters, reset_session, private routine protection (PLS-00302 when calling can_enroll externally), and ROLLBACK verification (75 enrollments and 0 test log rows remaining).

Question 3 :After the ROLLBACK, run print_session_summary again(before_reset_session).Explain why the counters did not go back to their earlier values.

Answer: When I ran registrar_pkg.print_session_summary right after ROLLBACK (before calling reset_session), the counters still displayed their accumulated values (Enrolled: 1, Rejected: 5, Scores saved: 1, Scores rejected: 1, GPA updates: 1) instead of going back to 0, even though all database table changes in ENROLLMENTS, STUDENTS, and REGISTRAR_LOG were undone.

 Oracle transaction control (COMMIT and ROLLBACK) applies only to database table data (DML), not to PL/SQL variables stored in session memory (PGA). Because the counters (g_cnt_enrolled, g_cnt_enr_rejected, etc.) are in-memory PL/SQL package state variables rather than table columns, a ROLLBACK does not reset them—they stay in session memory until registrar_pkg.reset_session is explicitly called, the package body is recompiled, or the session ends.

07_package_management.sql: Checked USER_OBJECTS and USER_SOURCE line counts, verified package dependencies in USER_DEPENDENCIES, recompiled registrar_pkg body with ALTER PACKAGE registrar_pkg COMPILE BODY, confirmed zero dependencies on Assignment 4 standalone routines, and dropped the 12 old standalone functions and procedures.

Question 4:explain why changing body does not force the objects that call the package to recompiled , while changing its specification can

Answer:  In Oracle PL/SQL, calling objects only depend on the package specification (the public contract), never on the package body. When you edit or recompile only the package body (CREATE OR REPLACE PACKAGE BODY ... or ALTER PACKAGE ... COMPILE BODY), the public procedure names, parameter lists, and return types stay identical. Because the contract that callers rely on has not changed, Oracle keeps all calling objects VALID and avoids unnecessary recompilation cascades.

The package specification defines the public interface (subprogram signatures, parameter types, and public constants) that external procedures, functions, views, and packages compile against. When you modify and recompile a package specification, Oracle cannot be sure whether a signature, data type, or constant changed, so it immediately marks all dependent calling objects as INVALID in USER_OBJECTS so they must be recompiled against the updated contract before running again.

---
## 2. Lessons Learned

This project helped me understand several important PL/SQL package concepts::

###2.1  Separating Package Specification and Body
I learned that the package specification acts as the public contract (showing only what outside callers need to see), while the package body holds the actual implementation and private helper routines.
### 2.2 Function and Procedure Overloading
I learned how to create multiple subprograms with the same name (student_name, seats_left, and enroll_student) as long as their parameter lists differ in data type or number of parameters, and how to chain one overloaded version to call the other so code is never duplicated.



### 2.3  Package State and One-Time Initialization

I learned how package-level variables keep their values across multiple procedure calls within the same session, and how the BEGIN ... END initialization block at the bottom of a package body runs once when the package is first referenced in a session.

---
## 3 Challenges Faced

### 3.1 Avoiding Duplicate Logic in Overloaded Procedures

When writing the two versions of enroll_student (one for p_course_id and one for p_course_code), writing the full enrollment and logging SQL twice would have made the package harder to maintain.

Solution: I made the p_course_code version look up the matching course_id and immediately call enroll_student(p_student_id, v_course_id, p_message), keeping all validation and logging logic in one single place.

  
### 3.2 Preventing Recompilation Invalidations

When updating constants in reg_constants_pkg, dependent packages (reg_util_pkg, registrar_pkg, and report_pkg) temporarily became INVALID in USER_OBJECTS.

Solution: I verified the dependency chain in USER_DEPENDENCIES and used ALTER PACKAGE ... COMPILE BODY to recompile the package bodies cleanly and confirm all objects returned to VALID status.

