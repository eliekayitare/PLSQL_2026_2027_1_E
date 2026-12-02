-- ================================================================================
-- SEBATWARE BONNY 28321
-- ================================================================================

## Files in this folder

| File | What it does |
|------|--------------|
| `01_setup_and_baseline.sql` | Creates the REGISTRAR_LOG table and its sequence (only if they do not exist yet) and runs the baseline queries (tuition per student, CS grades, old Assignment 4 objects). |
| `02_reg_constants_pkg.sql` | Package with all fixed values: grade limits, GPA rules, tuition rate, status names. Specification only, no body. |
| `03_reg_util_pkg.sql` | Package of small helper functions: letter grade, rounding, RWF format, student name and seats left (both overloaded). |
| `04_registrar_pkg.sql` | Main package: enroll a student (by course ID or course code), record a score, recalculate GPA and keep session counters. |
| `05_report_pkg.sql` | Report package: tuition calculation, student transcript and course report. |
| `06_integration_test.sql` | Full test (P1 to P15) of all packages together, ending with ROLLBACK so the data is not changed. |
| `07_package_management.sql` | Checks package status and dependencies, recompiles the registrar_pkg body and lists the old standalone functions and procedures. |
| `28321_Bonny_Sebatware_Assignment5.pdf` | Report with the code, screenshots and test results. |

## How to run

1. Connect to the database in VS Code (Oracle Developer Tools) or SQL Developer. The STUDENTS, COURSES and ENROLLMENTS tables must already exist.
2. Open the files **in order, 01 to 07**. The order matters: 04 and 05 use the packages from 02 and 03.
3. In each file press **F5** (Run Script) and read the results in the **Script Output** tab. To run one query only, click inside it and press **Ctrl + Enter**.
4. Make sure `SET SERVEROUTPUT ON` has run, otherwise the DBMS_OUTPUT messages will not appear.
5. File 06 ends with ROLLBACK, so you can run it again. If you add a COMMIT, the next run will show different results (for example "ALREADY ENROLLED").

## README Questions

Question 1 (Phase 1): Why does reg_constants_pkg have no package body?
reg_constants_pkg only declares constants, and each one gets its value directly in the specification, for example c_tuition_per_credit CONSTANT NUMBER(10) := 150000. The package declares no procedure or function, so there is nothing to implement. A body is only needed for subprogram code, private declarations or an initialization section, and this package needs none of them. That is why I compiled only the specification. In USER_OBJECTS, REG_CONSTANTS_PKG appears once, as a PACKAGE that is VALID, with no PACKAGE BODY row.
The other packages read the values directly. For example, report_pkg calculates tuition as p_credits * reg_constants_pkg.c_tuition_per_credit.
If the tuition rate changes next year, I only need to change c_tuition_per_credit (currently 150,000 RWF) in the specification and recompile it. My USER_DEPENDENCIES query shows which objects depend on REG_CONSTANTS_PKG: the package bodies of REG_UTIL_PKG, REGISTRAR_PKG and REPORT_PKG, all with dependency type HARD. When the specification is recompiled, those three bodies become INVALID. Their specifications are not affected, so code that calls them keeps working. Oracle recompiles the bodies automatically the next time they are used, or I can recompile them with ALTER PACKAGE ... COMPILE BODY.
I also noticed that my Phase 0 baseline query and my Phase 2 test query multiply by 150000 directly. Those queries would not follow a rate change, and only code that reads reg_constants_pkg.c_tuition_per_credit would. This shows why the rate should live in one constant.
Question 2 (Phase 3): What does the initialization section of registrar_pkg do, and when does it run?
The BEGIN ... END block at the end of the registrar_pkg body is its initialization section. It:
•	saves the session start time: g_session_start := SYSTIMESTAMP;
•	reads the semester of the most recent course (highest course_id) into g_current_sem;
•	uses 'Current' if no semester is found (NO_DATA_FOUND);
•	prints "registrar_pkg loaded for <semester>".
At the same moment, the private counters (g_enrolled, g_rejected, g_scores_saved, g_scores_rejected, g_gpa_updates) start at 0. This block runs once per database session, the first time anything in the package is used, and not on every call.
What I observed: during my Phase 5 test, I called print_session_summary three times: in P12, in P13 after reset_session, and again after ROLLBACK. Every time it showed "Session started : 2026-12-01 08:27:36" and "Current semester: Fall 2024". If the initialization ran on every call, the timestamp would have changed. It stayed the same, so the package state was created once and then reused for the whole session.
•	First call in a session: initialization runs. It sets the timestamp and semester, sets the counters to 0 and prints the loaded message.
•	Later calls in the same session: initialization does not run again. The timestamp stays the same and the counters keep their values.
•	Call from a new database session: initialization runs again, with a new timestamp and fresh counters.
Each session has its own copy of the package variables, so two users using the registrar at the same time never share counters.
Question 3 (Phase 5): Does ROLLBACK reset the session counters?
No. In Phase 5 I ran tests P1 to P13 as one transaction. I printed the summary (P12), called reset_session, printed it again (P13), then ran ROLLBACK and printed it a third time:
•	P12, before reset_session: Enrolled 0, Rejected 6, Scores saved 1, Scores rejected 1, GPA updates 1.
•	P13, after reset_session: all counters 0.
•	After ROLLBACK: all counters 0. The session start time (2026-12-01 08:27:36) and the semester (Fall 2024) were the same in all three.
The counters were already 0 before the ROLLBACK, because I had called reset_session in P13. ROLLBACK did not reset them.
ROLLBACK undoes the uncommitted database changes made in the current transaction: the updates at the start of the test (student 1049 suspended, course 115 limited to 3 seats), the score saved in P8, the GPA recalculation and the rows written to REGISTRAR_LOG. The counters are different. They are PL/SQL package variables kept in my session's memory, not rows in a table, so the transaction does not track them.
If I had run ROLLBACK before reset_session, the database changes would have been undone, but the summary would still have shown Rejected 6, Scores saved 1, Scores rejected 1 and GPA updates 1. Those counters would describe actions whose data no longer exists. In a real system, the counters should therefore be reset or adjusted after a rollback.
Question 4 (Phase 5): What is the difference between changing a package body and changing its specification?
The specification is the public contract. It lists the procedures, functions and parameters that other code may call. For example, enroll_student is overloaded: one version takes a course_id and the other a course_code. The body is the implementation, including private routines such as can_enroll and log_action. Callers cannot see these. When I called registrar_pkg.can_enroll from outside the package, I got PLS-00302, because can_enroll is not in the specification.
Changing only the body, for example the validation rules inside enroll_student, keeps the contract the same. In Phase 5 I recompiled it with ALTER PACKAGE registrar_pkg COMPILE BODY, and afterwards both REGISTRAR_PKG objects (PACKAGE and PACKAGE BODY) were VALID. My USER_DEPENDENCIES result explains why other code is unaffected: every dependency points at a package's specification (REFERENCED_TYPE = PACKAGE), never at another package's body.
Changing the specification, for example adding a parameter to enroll_student or removing reset_session, changes the contract. Every object that depends on it becomes INVALID and has to be recompiled. Any caller that no longer matches the new signature fails to compile. With reg_constants_pkg, recompiling the specification invalidates the bodies of reg_util_pkg, registrar_pkg and report_pkg.
So I keep the specification stable and make changes in the body whenever possible.
