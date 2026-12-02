## PL/SQL ASSIGNMENT 5

## 1. Project Description

Registrar Module 2.0 organizes shared constants, utility functions, registrar operations, and reports into four Oracle PL/SQL packages.

## 2. Requirements

Oracle Database with the AUCA lab data, Oracle SQL Developer, and a local clone of the class repository. The assignment specifies the LECTURER schema on XEPDB1.

## 3. Steps to Set Up the Database

Connect to the lab database and check the connected user, the lab tables, and the enrollment sequence. The captured verification run used SYSTEM on XEPDB1 and began with 75 enrollments.

## 4. Steps to Run the Assignment SQL Files

1. 01_setup_and_baseline.sql — preserve or create log objects and capture baseline queries.
2. 02_reg_constants_pkg.sql — create the shared constants specification.
3. 03_reg_util_pkg.sql — create and test the shared SQL-callable functions.
4. 04_registrar_pkg.sql — create the enrollment, score, GPA and session routines.
5. 05_report_pkg.sql — verify tuition, transcript and course reporting.
6. 06_integration_test.sql — run the transaction tests and verify rollback.
7. 07_package_management.sql — inspect package status, dependencies and retirement candidates.

## 5. Package Interfaces and Dependencies

The package specification shows what other code can use. The package body contains the implementation and keeps internal routines and variables private.

1. reg_constants_pkg - keeps shared values such as grade boundaries, GPA limits, and the tuition rate in one place. It only needs a specification because it contains constants.
2. reg_util_pkg - uses those constants to round scores, assign grades, and count available seats. It also formats student names and amounts in RWF. For example, seats_left accepts either a course ID or a course code and uses the same calculation for both.
3. registrar_pkg - uses the constants and utility functions to enroll students, save scores, and recalculate GPAs. The eligibility check (can_enroll), logging routine (log_action), and session counters stay private. Callers can view or reset the counters through the public procedures.
4. report_pkg uses - the constants for tuition and the utility functions to prepare transcripts and course reports.

## 6. Description of the Assignment Tasks

- Phase 0 — Setup and SQL Baseline
  The log table and sequence already existed.The tuition and grade distribution queries each returned 10 rows.The standalone object query returned 24 rows.
- Phase 1 — Constants Package
  The specification compiled and showed VALID.
- Phase 2 — Shared Utility Functions
  The specification and body compiled. The SQL test showed matching outputs for both student-name overloads and both seat-count
  overloads.
- Phase 3 — Registrar Operations and Session State
  The specification and body compiled. Two calls in the same session printed one load message and two summaries with the same start time.
- Phase 4 — Reports
  All 10 tuition comparisons matched.The transcript and Computer Science course report completed successfully.
- Phase 5 — Integration and Package Management
  P1–P15 matched the expected results and The retirement preview listed 12 candidates,and the registrar body recompiled successfully.

## 7. Lecturer’s Questions — Points to Explain

1. Why does the constants package have no body?
   all the constants are already defined in the specification. If the tuition rate changes, I’d update it there, check the dependent packages, and rerun the tuition test.
2. When does the package initialize?
   It initializes on the first call in each session. I called it twice in one session and saw the load message once. In a new session, I’d expect it to appear again.
3. What happened after rollback?
   Rollback restored the data, but the counters stayed the same because they’re stored in session memory. They returned to zero when I called reset_session.
4. Why can a specification change affect callers?
   Callers rely on the specification. Changing a parameter can mean updating or recompiling those callers. A body-only change keeps the same interface.

## 8. Lessons Learned and Challenges Encountered

## Challenges faced

The registrar package body gave an error when I ran it before adding all the procedures. After I completed the body, it compiled. The retirement preview also found that FN_CAN_ENROLL still used FN_SEATS_LEFT. I added the missing function to the list and ran the preview again. It showed zero outside dependencies.

## Lessons learned

I learned how packages keep related code together and let me keep helpers private. I also learned that ROLLBACK undoes database changes, while reset_session clears the package counters.
Displaying README.md.
