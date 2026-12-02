# Assignment 5 - Registrar Module 2.0 (Packages)

# 1. How the module is organised
Run the scripts in order on the lecturer schema (XEPDB1). Connect as lecturer in SQL Developer,
run SET SERVEROUTPUT ON, then run each file with F5.

Script                       Phase                           Content 

01_setup_and_baseline.sql       0                            REGISTRAR_LOG (kept if it exists, created if missing) and three baseline queries 
02_reg_constants_pkg.sql        1                            reg_constants_pkg, a specification only 
03_reg_util_pkg.sql             2                            reg_util_pkg with overloaded functions, and a SELECT test
04_registrar_pkg.sql            3                            registrar_pkg: enrollment, scores, GPA, session counters, initialization 
05_report_pkg.sql               4                            report_pkg: tuition, transcript, course report 
06_integration_test.sql         5                            Integration test P1 to P15, ends with ROLLBACK 
07_package_management.sql       6                            Package status, dependencies, recompile, retiring the old standalone objects 

Notes before running:
- Run 07 only at the end, because it drops my Assignment 4 functions and procedures.
- P14 is a commented block at the end of 06. To see the PLS-00302 error, remove the comment marks, run it,
  take the screenshot, then comment it out again so the script runs without errors.
- The test ends with ROLLBACK, so it can be repeated.

## 2. How the four packages depend on each other
- reg_constants_pkg uses nothing. It is the base of the module.
- reg_util_pkg uses reg_constants_pkg (grade limits, rounding step, Active status).
- registrar_pkg uses reg_constants_pkg and reg_util_pkg.
- report_pkg uses reg_constants_pkg and reg_util_pkg.
- registrar_pkg and report_pkg do not use each other.

So the order of creation is: constants, util, then registrar and report. A package must exist before the
package that uses it. I checked the dependencies with USER_DEPENDENCIES in script 07.

## 3. Public and private elements, and why

**reg_constants_pkg**
- Public: every constant (the grade limits, c_pass_mark, the score range and step, the GPA divisor and maximum,
  c_min_gpa_500, c_advanced_level, c_tuition_per_credit, the status values, and the five c_act_ log action names).
  The other three packages need them.
- Private: nothing. A constants package only exists to share values.

**reg_util_pkg**
- Public: letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf.
  They are used by the other packages, by the tests, and directly in SELECT statements.
- Private: nothing. Every function is useful to other programs.

**registrar_pkg**
- Public: enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session.
  These are what the Registrar's Office calls.
- Private, and why:
  - can_enroll: only a helper of enroll_student. If it were public, someone could use the rules without enrolling,
    and the rules could not be changed safely.
  - log_action: only the package should write to REGISTRAR_LOG, so the log can be trusted (R8).
  - g_enrolled, g_rejected, g_scores_saved, g_scores_rejected, g_gpa_updates: the session counters.
    Only the package routines may change them, so nobody can set a wrong number.
  - g_session_start and g_semester: internal state set once by the initialization section.

**report_pkg**
- Public: tuition_for_student, tuition_for_credits, student_transcript, course_report. They are the reports and
  the tuition functions that other programs need.
- Private: nothing at package level. The cursors are declared inside course_report, so they are local to it.

## 4. Design decisions
- No fixed value of the rules is typed in reg_util_pkg, registrar_pkg or report_pkg. They come from reg_constants_pkg.
- Functions only read data, so they can be used in SELECT. No package uses COMMIT or ROLLBACK (R9).
- Every rule has one home: can_enroll. Other routines call my own packages instead of repeating code.
- R2 counts any earlier enrollment of the student in the course as 'ALREADY ENROLLED'.
- For R4, a student with no GPA is treated as having a GPA below 3.0. The course level is the first digit of the
  number in the course code.
- In record_score the old score is read with MAX(), which always returns one row, so an unknown enrollment ID does
  not raise NO_DATA_FOUND.
- The current semester is read from COURSES with MAX(semester).

## 5. Approach for each task

**Task 0.1, log table.** I check USER_TABLES and USER_SEQUENCES and create REGISTRAR_LOG and REGISTRAR_LOG_SEQ with
EXECUTE IMMEDIATE only when they are missing, so the script works in both cases.

**Task 0.2, SQL baseline.** Three plain queries. The tuition baseline uses LEFT JOINs with the Active filter in the ON
part, so students with no enrollments show 0. The grade distribution counts A, B, C, D, F and ungraded for each
Computer Science course with CASE from the score, not from the stored grade. The third query lists the current
functions and procedures with their status.

**Task 1, reg_constants_pkg.** A package specification only. Every fixed value of the rules is a CONSTANT whose
name starts with c_.

**Task 2, reg_util_pkg.** Seven functions that do not change data. letter_grade uses CASE, round_score divides by the
step, rounds and multiplies back, student_name and seats_left are overloaded, seats_left by course code calls
seats_left by course ID, and format_rwf formats the amount as text. One SELECT per function proves they work in SQL.

**Task 3.1, specification of registrar_pkg.** Exactly the routines the task lists, nothing more.

**Task 3.2, private routines.** can_enroll checks the six rules in the required order and returns at the first failure.
log_action writes one row to REGISTRAR_LOG. The course-code version of enroll_student finds the course ID ('COURSE NOT
FOUND' when there is none) and calls the ID version, so the enrollment logic exists only once.

**Task 3.3, public procedures.** enroll_student, record_score and recalculate_gpa behave as in Assignment 4, but use
reg_util_pkg and reg_constants_pkg instead of the old standalone objects. Messages have the form
'Enrolled: [name] in [code] ([semester])', 'Rejected: [reason]' and 'Score saved: 87.5 (B)'.

**Task 3.4, session state and initialization.** Private variables count the enrolled, rejected, saved and rejected
scores and the GPA updates. print_session_summary prints them with the start time and reset_session sets them to zero.
The initialization section records SYSTIMESTAMP, reads the current semester from COURSES, and prints
'registrar_pkg loaded for [semester]'.

**Task 4.1, tuition.** tuition_for_credits multiplies by the rate constant. tuition_for_student sums the credits of the
Active enrollments and calls tuition_for_credits. A SELECT for students 1001 to 1010 is compared with the Phase 0 baseline.

**Task 4.2, student_transcript.** A cursor FOR loop prints one line per course, then the GPA, the total credits and the
tuition formatted with format_rwf.

**Task 4.3, course_report.** An explicit outer cursor (OPEN, FETCH, CLOSE) goes through the courses and an inner cursor with a
parameter goes through the enrollments of each course. Seats left come from seats_left and the grade distribution from
letter_grade, counted with CASE. I compared my Computer Science output with the Phase 0 grade distribution query.

**Task 5.1, integration test.** One block with the test conditions, the requests P1 to P12, then ROLLBACK, and SQL that
proves 75 enrollments and no test rows in the log. The ID of the enrollment from P1 is found with SQL, not typed.
P13 resets the session, and P14 calls the private function from outside to show PLS-00302.

**Task 5.2, package management.** The script lists my four packages with status and source lines, shows which packages
depend on reg_constants_pkg and reg_util_pkg, recompiles registrar_pkg with ALTER PACKAGE ... COMPILE BODY, checks with
USER_DEPENDENCIES that no package uses the old objects, drops them, and lists USER_OBJECTS again.

## 6. README questions

**Question 1 (Phase 1): why does reg_constants_pkg have no body, and what must be recompiled if the tuition rate changes?**
A body is only needed when a package contains something that has code, such as a function, a procedure or a cursor,
or when it needs an initialization section. A constants package only holds constants, and their values are written in
the specification, so there is nothing for a body to do. If the tuition rate changes next year, I change
c_tuition_per_credit in the specification. That changes the interface, so the objects that depend on the package become
INVALID and must be recompiled. The code that really uses the rate is report_pkg (tuition_for_credits), and the other
packages that use the constants package are also marked invalid. Oracle recompiles them automatically the next time they
are used, or I can do it myself with ALTER PACKAGE ... COMPILE and check USER_OBJECTS.

**Question 2 (Phase 3): when does the initialization section run, and what did I observe?**
The initialization section of registrar_pkg runs once per session, the first time anything in the package is used in that
session. When I called the package a second time in the same session, the message 'registrar_pkg loaded for [semester]'
was not printed again and the session start time was the same. When I connected again in a new session, the section ran
again, the message was printed again, and the start time was new, because every session has its own copy of the package.

**Question 3 (Phase 5): why did the counters not go back after ROLLBACK?**
Package variables live in the memory of the session, not in the database. ROLLBACK only undoes database changes (the
inserted enrollments, the updated scores and GPA, and the log rows). So when I ran print_session_summary after the
ROLLBACK, it still showed Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1. They only become zero
with reset_session (P13).

**Question 4 (Phase 5): why does changing a package body not force the callers to be recompiled, while changing the specification can?**
Other programs depend on the specification, which is the public interface, and not on the body. When I recompile a body
and the specification is the same, the interface has not changed, so the callers stay VALID. When the specification changes,
for example a parameter or a constant, the callers may no longer be correct, so Oracle marks them INVALID and they must be
recompiled.

## 7. Lessons learned
- **Task 0.1:** a script can work whether an object exists or not, by checking the data dictionary first and using
  EXECUTE IMMEDIATE for DDL inside PL/SQL.
- **Task 0.2:** a filter on the outer-joined table belongs in ON, not WHERE, or the empty rows disappear. Counting grades
  from the score and not from the stored grade shows that stored data can be wrong.
- **Task 1:** a specification can hold values without a body, and one edit changes the rule everywhere.
- **Task 2:** overloading lets one name work with different parameter lists, and Oracle chooses by the number and type of
  the parameters. A function used in SELECT must not change data.
- **Task 3.1:** the specification is the contract. Other programs only see what is in it.
- **Task 3.2:** private routines protect rules and the log, and a private routine must be written before the routine that uses it.
- **Task 3.3:** reusing my own functions keeps the rules in one place, and OUT parameters carry messages back to the caller.
- **Task 3.4:** package variables are session state, the initialization section runs once per session, and ROLLBACK does not reset them.
- **Task 4:** one function can call another so a rule exists once (tuition), a cursor FOR loop is shorter than OPEN, FETCH, CLOSE,
  and a cursor with a parameter can be reopened for every course.
- **Task 5.1:** the caller decides COMMIT or ROLLBACK (R9), IDs must be found with SQL, and every case is easier to read in its own test.
- **Task 5.2:** USER_OBJECTS, USER_SOURCE and USER_DEPENDENCIES show what the database knows about my code, and old objects
  should only be dropped after checking that nothing uses them.
- **Git:** I work on my own branch, check with git status, commit in steps, push, and check my branch on GitHub, not main.

## 8. Challenges
- **Task 0.1:** writing one script that works in both cases (table present or not).
- **Task 0.2:** keeping students and courses with no enrollments in the results.
- **Task 2:** overloading. Two versions that both take a single NUMBER are not allowed, so I made the versions differ in the type of the parameter.
- **Task 3.2:** keeping can_enroll private and still using it from two public procedures, and the order of the rules.
- **Task 3.3:** the course-code version needs the course ID first, so it finds it and then calls the ID version, even when the code does not exist.
- **Task 3.4:** counters must change in every public procedure, and the counters do not follow ROLLBACK.
- **Task 4.3:** resetting the counters for every course and adding the department total without mixing the courses.
- **Task 5.1:** the test must run in one transaction and be repeatable, so it ends with ROLLBACK.
- **Task 5.2:** dropping the old objects safely, only after the dependency query shows that nothing uses them.
- **Git (real problems I met):** cloning gave "Connection was reset" and I fixed it by changing my network. My Desktop is inside
  OneDrive, so my repository was not at the usual path. A new branch starts as a copy of main, so other students' files were on
  my branch and I removed them with git rm. Git only pushes committed files, so I check with git status and git ls-tree.

## 9. What I can do if I have more time
- **Task 0:** add an index on the log table, and a baseline query for the number of Active enrollments per student.
- **Task 1:** add constants for the other status names and put the grade limits in a table, so they can change without recompiling.
- **Task 2:** add checks for bad input (negative amounts in format_rwf) and a third student_name version.
- **Task 3:** add custom exceptions for each rejection, a waiting list for full courses, and a summary by course.
- **Task 4:** print the reports in neat columns, add the percentage of each grade, and a report for all the students of a course.
- **Task 5:** add more tests with wrong input and edge cases (a score of exactly 0 and 100), and a script that shows the
  VALID/INVALID status of every package before and after the changes.

