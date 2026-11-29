- Student: Nelia Pius Okumu
- Student ID: 28215
- Course: Database with PL/SQL
- Assignment: Assignment 5
1. Introduction
This assignment rebuilds the Registrar Module from Assignment 4 by organizing related standalone procedures and functions into PL/SQL packages. The package structure separates shared constants, reusable utility functions, registrar operations, and reports. It demonstrates package specifications and bodies, public and private elements, overloading, package initialization, session state, dependencies, and transaction control.
2. Technologies
- Oracle Database
- Oracle SQL Developer
- SQL and PL/SQL
- DBMS_OUTPUT
3. Project files and execution order
Run the scripts in the following order:
File	Purpose
01_setup_and_baseline.sql	Checks/creates REGISTRAR_LOG and its sequence when needed; runs baseline queries.
02_reg_constants_pkg.sql	Creates the constants package specification.
03_reg_util_pkg.sql	Creates the utility package specification and body.
04_registrar_pkg.sql	Creates the registrar package specification and body.
05_report_pkg.sql	Creates the report package specification and body.
06_integration_test.sql	Runs the Phase 5 integration tests.
07_package_management.sql	Checks package status/dependencies, recompiles the registrar body, and retires old standalone registrar routines.


The scripts use the existing student, course, enrollment, and other schema objects from the earlier assignment.
4. Package design
4.1 REG_CONSTANTS_PKG
This package specification centralizes the fixed values used by the module:
- Grade boundaries for A, B, C, and D, and the pass mark.
- Minimum and maximum score and the score-rounding step of 0.5.
- GPA divisor, maximum GPA, and minimum GPA for 500-level courses.
- Tuition rate of RWF 150,000 per credit.
- Active status and the five registrar log action names.
It has no package body because it only declares constants; it has no executable procedures or functions to implement. Centralizing the values avoids repeating business-rule values in multiple packages.
4.2 REG_UTIL_PKG
The utility package exposes reusable functions:
- letter_grade(p_score) converts a score to a letter grade.
- round_score(p_score) rounds a score to the nearest 0.5.
- student_name(p_student_id) returns a student's name by ID.
- The overloaded student_name(p_first_name, p_last_name) combines supplied name parts.
- seats_left(p_course_id) calculates seats by course ID.
- The overloaded seats_left(p_course_code) calculates seats by course code.
- format_rwf(p_amount) formats a monetary amount in Rwandan Francs.
Overloading means using the same routine name with different parameter lists. Oracle selects the appropriate version from the argument types and number of parameters. Two routines with the same name and identical parameter signatures cannot be distinguished by overloading. The course-code version of seats_left resolves the course ID and reuses the ID-based function so that the calculation is not duplicated.
4.3 REGISTRAR_PKG
The public interface contains:
- Two overloaded enroll_student procedures: one accepts a course ID and the other a course code.
- record_score validates and records a score.
- recalculate_gpa returns the old and new GPA through OUT parameters.
- print_session_summary displays session counters.
- reset_session resets the counters.
The enrollment operation checks the rules in the package implementation, including whether the student exists and is Active, whether the student is already enrolled, whether the course has a seat, and whether the GPA requirement for a 500-level course is met. Score recording validates the score, rounds it to the nearest 0.5, and assigns a letter grade. Relevant actions are written to REGISTRAR_LOG.

Private implementation elements in the package body include can_enroll, log_action, session counters, the session start time, and the current-semester variable. can_enroll is an internal eligibility helper; log_action centralizes logging. These are private because callers should use the public registrar operations rather than call internal implementation routines directly.

The package initialization section records the start time, retrieves the current semester, and prints a package-loaded message when the package is first referenced in a database session. Package variables retain their values within that session until reset or until the session ends.
4.4 REPORT_PKG
The report package exposes:
- tuition_for_credits(p_credits) to calculate tuition from credits.
- tuition_for_student(p_student_id) to calculate tuition for a student's Active enrollments.
- student_transcript(p_student_id) to display enrollment/course details, score and grade information, GPA, credits, and tuition.
- course_report(p_department DEFAULT NULL) to display course information, seat availability, and grade distribution, optionally filtered by department.
tuition_for_student reuses tuition_for_credits rather than duplicating the tuition calculation. The transcript uses a cursor FOR loop. The course report uses an explicit outer cursor and a parameterized inner cursor.
5. Package dependencies
The package-management query checks dependencies through Oracle's USER_DEPENDENCIES view. The package bodies use the shared constants and utility functions. In particular, REGISTRAR_PKG and REPORT_PKG use REG_CONSTANTS_PKG and REG_UTIL_PKG; the utility implementation uses the constants package. This design keeps common rules and calculations in shared packages.
6. Transaction control and package state
The package routines do not issue COMMIT or ROLLBACK; transaction control is left to the caller. The integration script uses ROLLBACK to undo its database test changes.

A rollback reverses transactional database changes, but it does not automatically restore PL/SQL package variables. The integration test calls reset_session in P13 before its P15 summary. Therefore, the zero counters shown in the P15 screenshot follow the explicit reset in P13; they should not be interpreted as rollback resetting package variables.
7. Integration tests and observed results
The integration script covers enrollment by ID and course code, duplicate enrollment, low GPA, inactive student, full course, unknown course code, both seats_left overloads, valid and invalid scores, GPA recalculation, tuition, session summary/reset, private-routine access, and rollback.

The screenshots supplied with this submission show these observations:
- P1: enrollment of student 1010 in CS202 succeeded, with enrollment ID 76 visible in the database checks.
- P7: both overloads returned 15 seats in the later verification. The diagnostic query showed capacity 25 and 10 Active enrollments, so 25 − 10 = 15. This differs from the assignment's expected 14 and reflects the database state shown in the evidence.
- P8: score 87.3 was stored as 87.5 and assigned grade B.
- P9: invalid score was rejected.
- P10: the original integration output showed old GPA 2.8 and new GPA 2.8. A later separate verification block, after recording score 87.3 for enrollment 76, showed old GPA 2.8 and new GPA 3.5. These are separate observed executions and are both retained as evidence; the latter is not represented as the original P10 result.
- P12: the screenshot showed Students enrolled 0, Enrollments rejected 0, Scores saved 0, Scores rejected 1, and GPAs updated 0. This did not match the expected accumulated totals, so the actual screenshot output is reported rather than replaced with expected values.
- P13: all five session counters displayed zero after reset_session.
- P14: calling registrar_pkg.can_enroll externally produced PLS-00302, demonstrating that the private routine is not part of the public package interface.
- P15: rollback completed and the session summary displayed zero counters after the earlier P13 reset.
Other screenshots document package compilation, dependency checks, package-body recompilation, and removal of the old standalone registrar routines. The PDF report contains the supplied screenshots as evidence.
8. Package management
07_package_management.sql lists the four packages, their object types, compilation status, and source line counts; queries dependencies; recompiles REGISTRAR_PKG's body; checks its status; verifies that no package depends on the old standalone registrar routines; drops those old routines; and lists the remaining objects.

The REG_CONSTANTS_PKG specification intentionally has no body. The remaining unrelated standalone procedures are not part of the old Registrar Module routines removed by this script.
9. Answers to the README questions
Q1. Why does REG_CONSTANTS_PKG have no package body, and what must happen if the tuition rate changes?
It has no body because it only declares constants and has no executable procedures or functions. If the tuition rate changes, c_tuition_per_credit is updated in the package specification. Because other package bodies depend on the constants package, changing its specification can invalidate dependent objects. Their statuses should be checked and invalid dependent objects recompiled.
Q2. What happens when a package is first referenced in a session?
The package initialization section runs when the package is first referenced in that database session. It initializes package state and records the session start time. It does not run again on every call in the same session. A new database session has its own package state and runs initialization when the package is first referenced there.
Q3. Why do package counters not automatically return to earlier values after ROLLBACK?
Package variables are session state, not transactional table data. ROLLBACK undoes database changes but does not roll back package variables. In this test sequence, P13 explicitly calls reset_session before P15, which explains why the P15 screenshot shows zero counters.
Q4. Why does recompiling a package body normally not require dependent packages to be recompiled?
The package specification defines the public interface used by callers. Recompiling only the body while leaving the specification unchanged does not change that interface, so dependent objects normally do not need recompilation. Changing the specification can invalidate dependent objects because the public interface may have changed.
10. Lessons learned and challenges
This assignment provided practice in organizing standalone PL/SQL routines into packages, separating specifications from bodies, defining public and private elements, overloading routines, using constants, maintaining session state, initializing packages, checking dependencies, and managing transactions.

A challenge was ensuring that existing registrar operations were moved into packages without losing their functionality. Another was understanding the difference between transactional database changes and package session variables. The integration evidence also showed that actual test results can depend on the current database data and execution sequence, so results must be checked and documented accurately.
11. Conclusion
The Registrar Module was reorganized into four packages: REG_CONSTANTS_PKG, REG_UTIL_PKG, REGISTRAR_PKG, and REPORT_PKG. The new structure separates constants, reusable utilities, registrar operations, and reports. It demonstrates package encapsulation, overloading, initialization, session state, dependencies, and transaction control, providing a more organized structure than the standalone routines from Assignment 4.
