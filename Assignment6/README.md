# ASSIGNMENT 6 — ORACLE DATABASE INTEGRITY, TRIGGER AUTOMATION, AUDITING AND REPORTING

**Student:** MUGABE Alexis  
**Registration ID:** 20251SEN154  
**Course:** DATABASE DEVELOPMENT WITH PL/SQL  
**Academic Year:** 2026/2027  
**Repository:** `PLSQL_2026_2027_1_E`  
**Assignment Branch:** `20251SEN154_Alexis_MUGABE_assignment6`

---

## 1. Project Overview

This assignment extends an Oracle-based student registration database by introducing database-side controls for data quality, enrollment rules, capacity management, change tracking and operational reporting.

The implementation uses PL/SQL packages and database triggers so that important business rules are enforced inside the database whenever relevant data is inserted, updated or deleted. This approach helps ensure that the same rules apply regardless of which application or SQL session performs the operation.

The work is organized into seven SQL scripts. They establish the audit structures, prepare reusable trigger support, implement validation and control triggers, record enrollment changes, provide reporting services, run an end-to-end verification and finish with trigger administration checks.

The assignment uses the existing academic registration entities **STUDENTS**, **COURSES** and **ENROLLMENTS**, together with supporting objects established by the earlier database work.

## 2. Main Objectives

The objectives of this implementation are to:

1. Prepare an audit table and sequence for recording changes to enrollment records.
2. Establish a consistent mechanism for reporting rule violations through application-specific Oracle error codes.
3. Validate and normalize student information before it is stored.
4. Apply enrollment defaults and enforce student eligibility and course-specific GPA requirements.
5. Validate scores and derive grades consistently from scores.
6. Protect courses from unsafe deletion or capacity reductions.
7. Record enrollment inserts, updates and deletes for later review.
8. Apply enrollment status changes when a student's status changes from Active to another status.
9. Prevent operations that would cause a course to exceed its permitted enrollment capacity.
10. Provide a maintenance mode that can temporarily restrict enrollment changes.
11. Produce tuition, transcript, course and audit reports using PL/SQL package services.
12. Test the implementation and verify that database objects are valid and triggers are enabled.

## 3. Database Scope and Main Entities

The scripts operate on an existing registration database. They do not create the complete STUDENTS, COURSES or ENROLLMENTS application schema. Those tables and the supporting objects from the earlier assignment must already exist.

| Entity / object | Role in the assignment |
|---|---|
| `STUDENTS` | Stores student identity, contact information, status and GPA. |
| `COURSES` | Stores course details, department, credits and maximum student capacity. |
| `ENROLLMENTS` | Connects students to courses and stores enrollment status, date, score and grade. |
| `ENROLLMENT_AUDIT` | Stores a history of enrollment insert, update and delete operations. |
| `ENROLLMENT_AUDIT_SEQ` | Generates audit identifiers. |
| `TRG_SUPPORT_PKG` | Centralizes rule error codes and maintenance-mode operations. |
| `REPORT_PKG` | Provides tuition calculations and student, course and audit reports. |

### 3.1 Existing supporting objects

The scripts refer to supporting objects from the earlier database work. Before execution, confirm that the following are present and valid:

- `REG_CONSTANTS_PKG` — provides registration constants, including the Active status, score boundaries and tuition-per-credit value.
- `REG_UTIL_PKG` — provides utility operations such as grade calculation, score rounding, seat calculation and RWF formatting.
- `ENROLLMENT_SEQ` — supplies enrollment identifiers used by the test scripts.
- The source tables and columns referenced by the scripts, including student GPA/status, course code/credits/department/capacity, and enrollment date/status/score/grade.

The assignment scripts also use Oracle features such as PL/SQL, database triggers, package specifications and bodies, sequences, `DBMS_OUTPUT`, dictionary views and transaction control.

## 4. Business Rules Implemented

The triggers and support package implement the following rule groups. The rule descriptions below summarize the behavior expressed in the supplied SQL scripts.

| Rule | Description | Main enforcement point |
|---|---|---|
| **R1** | Student data is normalized and validated. Names are trimmed and formatted, email is converted to lowercase and checked, and status is restricted to the permitted values. | `TRG_STUDENTS_VALIDATE` |
| **R2** | Missing enrollment date and enrollment status receive default values during insertion. | `TRG_ENROLLMENTS_BEFORE_INSERT` |
| **R3** | Only a student whose status is Active may be enrolled. | `TRG_ENROLLMENTS_BEFORE_INSERT` |
| **R4** | Active enrollment capacity is checked so a course cannot exceed its permitted number of students. | `TRG_ENROLLMENTS_CAPACITY` |
| **R5** | Scores must be within the configured minimum and maximum. Valid scores are rounded to the nearest 0.5 and the corresponding grade is calculated. | `TRG_ENROLLMENTS_SCORE` |
| **R6** | A grade cannot be independently supplied or changed without changing the score; the grade is derived from the score. | `TRG_ENROLLMENTS_SCORE` |
| **R7** | Enrollment changes are recorded and made available through the audit report. | `TRG_ENROLLMENTS_AUDIT`, `REPORT_PKG.AUDIT_REPORT` |
| **R8** | When a student changes from Active to another status, that student's Active enrollments are changed to Dropped. | `TRG_STUDENTS_STATUS_CASCADE` |
| **R9** | A course with enrollments cannot be deleted, and its capacity cannot be reduced below its current Active enrollment count. | `TRG_COURSES_PROTECT` |
| **R10** | Maintenance mode can block enrollment insert, update or delete operations while maintenance is active. | `TRG_ENROLLMENTS_MAINTENANCE`, `TRG_SUPPORT_PKG` |
| **R11** | Enrollment in a 500-level course requires the student to meet the minimum GPA of 3.0. | `TRG_ENROLLMENTS_BEFORE_INSERT` |

### 4.1 Centralized error handling

`TRG_SUPPORT_PKG` defines named constants for the application errors and exposes a common `RAISE_ERROR` procedure. This keeps error handling consistent and avoids repeating error numbers and message construction in each trigger.

| Error code | Meaning in the supplied scripts |
|---|---|
| `-20101` | Invalid student data |
| `-20102` | Student is not Active |
| `-20103` | Course is full |
| `-20104` | Invalid score |
| `-20105` | Grade cannot be changed directly |
| `-20106` | Course is in use |
| `-20107` | Course capacity is too low |
| `-20108` | Maintenance mode is on |
| `-20109` | Student GPA is too low |

The database raises these application errors when a tested operation violates the corresponding rule. The error text may include additional details about the affected student, course or value.

## 5. Database Objects and PL/SQL Techniques

### 5.1 Sequences and audit table

The first script creates `ENROLLMENT_AUDIT_SEQ` and `ENROLLMENT_AUDIT`. The audit table stores the enrollment identifier, student and course identifiers, action type, old and new status, old and new score, old and new grade, database user and change timestamp.

The action column uses:

- `I` for an insert;
- `U` for an update;
- `D` for a delete.

The audit identifier is generated from the sequence. The user and timestamp columns have defaults so that each audit record can identify who made the change and when it was recorded.

### 5.2 Trigger support package

`TRG_SUPPORT_PKG` contains:

- Named constants for the assignment's application error codes.
- A public `RAISE_ERROR` procedure for raising a standard error with an optional detail message.
- A `SET_MAINTENANCE_MODE` procedure for enabling or disabling maintenance mode.
- An `IS_MAINTENANCE_MODE` function for checking the current package-level maintenance flag.
- A private error-text function and a private package variable that stores the maintenance flag.

The maintenance flag starts as `FALSE`. It is changed through the package procedure rather than by direct access to the private variable.

### 5.3 Validation and protection triggers

The validation script defines four row-level `BEFORE` triggers:

- `TRG_STUDENTS_VALIDATE` — normalizes student names and email, supplies the default status when missing and validates the allowed status and email format.
- `TRG_ENROLLMENTS_BEFORE_INSERT` — supplies missing enrollment date and status, checks that the student is Active, and enforces the GPA requirement for 500-level courses.
- `TRG_ENROLLMENTS_SCORE` — validates the score range, rounds valid scores to the nearest 0.5 and derives the grade. It also rejects direct grade-only changes.
- `TRG_COURSES_PROTECT` — prevents deletion of a course that has enrollments and prevents a capacity reduction below the current Active enrollment count.

### 5.4 Audit, cascade and statement-level triggers

The fourth script adds four project triggers:

- `TRG_ENROLLMENTS_AUDIT` is an `AFTER EACH ROW` trigger for enrollment inserts, updates and deletes. It stores the old and new values as appropriate in the audit table.
- `TRG_STUDENTS_STATUS_CASCADE` is an `AFTER EACH ROW` trigger for student status updates. When a student moves from Active to another status, the student's Active enrollments are changed to Dropped.
- `TRG_ENROLLMENTS_CAPACITY` is an `AFTER STATEMENT` trigger for enrollment inserts or status updates. It checks the resulting Active enrollment counts after the statement and rejects a statement that leaves a course over capacity.
- `TRG_ENROLLMENTS_MAINTENANCE` is a `BEFORE STATEMENT` trigger for enrollment inserts, updates and deletes. It blocks those operations while maintenance mode is enabled.

The same script contains a temporary capacity-trigger experiment used for the assignment's demonstration. The experiment trigger is dropped after its test and is not intended to remain as a permanent project trigger.

### 5.5 Reporting package, functions and procedures

`REPORT_PKG` groups tuition calculations and report procedures in one package.

**Functions**

- `TUITION_FOR_CREDITS(p_credits)` calculates tuition by multiplying the supplied credits by the tuition-per-credit constant from `REG_CONSTANTS_PKG`.
- `TUITION_FOR_STUDENT(p_student_id)` totals the credits for the selected Active student’s Active enrollments and passes that total to the tuition calculation function.

**Procedures**

- `STUDENT_TRANSCRIPT(p_student_id)` displays the student's name, identifier, GPA, Active courses, course credits, scores, grades, total credits and formatted tuition. It also handles a student identifier that is not found.
- `COURSE_REPORT(p_department)` displays courses for the selected department, or all departments when the parameter is omitted. It reports course credits, seats left and grade distribution, including ungraded enrollments.
- `AUDIT_REPORT(p_since)` displays enrollment audit activity from the supplied timestamp onward. If no timestamp is supplied, it uses the start of the current day.

**Cursor techniques**

The course report uses an explicit cursor to process the selected courses and a parameterized cursor to retrieve enrollments for each course. The audit report uses an explicit outer cursor for enrollments with audit activity and a parameterized inner cursor for the changes belonging to each enrollment. The report counts insert, update and delete actions while displaying the recorded change details.

## 6. Description of the Seven SQL Files

Run the scripts in the sequence below because later files depend on objects created earlier.

| Order | SQL file | Phase | Purpose |
|---:|---|---|---|
| 1 | `01_setup_and_baseline.sql` | 0 | Creates the audit sequence and table, describes the audit table and runs three initial baseline queries. |
| 2 | `02_trg_support_pkg.sql` | 1 | Creates and tests `TRG_SUPPORT_PKG`, including centralized error handling and maintenance-mode controls. |
| 3 | `03_validation_triggers.sql` | 2 | Creates and tests the four student, enrollment and course validation/protection triggers. |
| 4 | `04_audit_cascade_triggers.sql` | 3 | Creates and tests enrollment auditing, student-status cascade, capacity enforcement and maintenance-mode triggers. It also performs the temporary trigger experiment. |
| 5 | `05_report_pkg_audit.sql` | 4 | Creates `REPORT_PKG`, retains tuition and academic reporting services, adds the audit report and tests the reporting functions and procedures. |
| 6 | `06_go_live_test.sql` | 5.1 | Runs the integrated readiness checks across the rules and reporting features, then rolls back the controlled test transaction. |
| 7 | `07_trigger_management.sql` | 5.2 | Checks trigger status, demonstrates audit-trigger disable/enable behavior, verifies object validity and reruns the baseline checks. |

## 7. Baseline Verification

The first script runs three queries before the new triggers are installed. The seventh script runs the same checks again after implementation.

### 7.1 Grade mismatch check

The query compares the stored grade with the grade calculated from the enrollment score. It displays graded enrollments where the stored grade is missing or differs from the grade expected from the score thresholds in the SQL statement.

### 7.2 Course capacity check

The query counts Active enrollments for each course and displays courses where the Active enrollment count exceeds `MAX_STUDENTS`. An empty result is a valid outcome: it means the query did not find a course over capacity.

### 7.3 Student formatting check

The query identifies student records whose email is not lowercase or whose first or last name does not match the `INITCAP` format used by the assignment. It helps compare the original data condition with the normalization behavior applied by the student validation trigger.

## 8. Testing and Verification Plan

The scripts include focused tests as well as an integrated go-live test. `SET SERVEROUTPUT ON` is used so that messages printed through `DBMS_OUTPUT.PUT_LINE` can be viewed in the SQL client.

### 8.1 Support-package tests

The Phase 1 tests check that:

- A course-full error is raised with an explanatory detail.
- An invalid-score error is raised without an additional detail.
- Maintenance mode starts OFF, can be switched ON and can be switched OFF again.
- The earlier `REG_UTIL_PKG` grade function remains callable.

### 8.2 Validation-trigger tests

The Phase 2 tests check that:

- Student names and email are normalized and a missing status receives its default.
- An invalid email is rejected with `-20101`.
- An unsupported student status is rejected with `-20101`.
- A new enrollment receives its default date and status.
- A student with an insufficient GPA cannot enroll in the tested 500-level course (`-20109`).
- A non-Active student cannot be enrolled (`-20102`).
- A score of 87.3 is stored as 87.5 and receives grade B.
- An out-of-range score is rejected (`-20104`).
- A grade-only change is rejected (`-20105`).
- A course with enrollments cannot be deleted (`-20106`).
- A capacity of 3 is accepted for the tested course, while a capacity of 2 is rejected when it is below the Active enrollment count (`-20107`).

### 8.3 Audit and cascade tests

The Phase 3 tests check that:

- Enrollment insert, update and delete operations produce audit rows.
- Changing a student's status away from Active changes that student's Active enrollments to Dropped.
- An insert that would exceed the tested course capacity is rejected with `-20103` and is undone.
- A delete attempted while maintenance mode is ON is rejected with `-20108`.
- Maintenance mode is switched OFF again after the test.
- The temporary row-level capacity-trigger experiment is removed after its demonstration.

### 8.4 Reporting tests

The Phase 4 tests call the tuition function and exercise the audit report. The audit test performs an insert, updates and a delete, then displays the audit records. A future timestamp is also supplied to demonstrate the no-results case.

### 8.5 Integrated go-live tests

`06_go_live_test.sql` runs the end-to-end checks labelled G1 through G18. These cover baseline grade consistency, student normalization, invalid student data, enrollment defaults, GPA restrictions, student-status cascading, student eligibility, course capacity, score rounding, invalid scores, direct grade changes, course deletion protection, maintenance mode and audit reporting.

The script captures starting values, runs its controlled tests, displays audit information and finally issues `ROLLBACK`. It then checks that the main data counts and selected values have returned to their starting state. The script itself includes an expected baseline of 71 scored enrollments and zero grade mismatches for its referenced dataset; compare the actual output with the environment being used rather than assuming that every database contains identical data.

### 8.6 Final trigger-management checks

The final script:

1. Lists triggers associated with `STUDENTS`, `COURSES` and `ENROLLMENTS`.
2. Temporarily disables `TRG_ENROLLMENTS_AUDIT`.
3. Performs a test update and checks that the disabled trigger does not write the corresponding audit record.
4. Enables the audit trigger again.
5. Checks trigger and database object statuses.
6. Runs the three baseline queries again.

The audit trigger should be re-enabled after the demonstration. Do not leave it disabled during normal operation.

## 9. Execution Instructions

### 9.1 Before running the scripts

1. Connect to the intended Oracle schema using an account with permission to create and manage the required tables, sequence, packages and triggers.
2. Confirm that the earlier assignment's source tables and supporting packages are present.
3. Confirm that the test data required by the scripts is available. Some tests refer to specific student, course and enrollment identifiers, so the source data must match the assumptions in the supplied scripts.
4. Enable script output in the SQL client. The scripts include `SET SERVEROUTPUT ON`.
5. Keep a copy of the original database or use an appropriate test schema before running the assignment.

### 9.2 Run order

Execute each complete file in this exact order:

```text
01_setup_and_baseline.sql
02_trg_support_pkg.sql
03_validation_triggers.sql
04_audit_cascade_triggers.sql
05_report_pkg_audit.sql
06_go_live_test.sql
07_trigger_management.sql
```

Use the SQL client's script-running command (for example, **Run Script** in Oracle SQL Developer) for files containing SQL*Plus-style commands such as `SET SERVEROUTPUT ON` and PL/SQL blocks terminated with `/`.

### 9.3 Review execution output

After each file:

- Review the `DBMS_OUTPUT` messages.
- Check that the expected test cases report `PASS` where the expected condition is met.
- Review any Oracle compilation errors before continuing.
- Use `USER_ERRORS`, `USER_OBJECTS` and `USER_TRIGGERS` queries included in the scripts to inspect object compilation and trigger status.

If an object is invalid, inspect its compilation errors and resolve the underlying dependency or source issue before treating the phase as complete.

## 10. Transaction Safety and Operational Notes

The test scripts include `ROLLBACK` statements to undo their controlled DML tests. The go-live test also compares selected values before and after its rollback. These measures are intended to prevent the demonstration data changes from being retained.

However, the setup script uses dynamic `DROP TABLE` and `DROP SEQUENCE` statements before recreating the audit objects. Oracle DDL statements perform implicit commits. Therefore, run the setup and other DDL scripts in a controlled development or test schema and take appropriate backups before execution. Do not assume that a later `ROLLBACK` can reverse DDL operations.

The trigger-management script deliberately uses `ALTER TRIGGER` to disable and then enable the audit trigger. Oracle DDL also commits implicitly. Confirm that the trigger is enabled after the test.

Maintenance mode is stored in a package variable. It is a package-level runtime flag, not a persistent maintenance-status table. Its value is managed through `TRG_SUPPORT_PKG` in the database session where the package state is used.

## 11. Expected Final State

After successful execution and verification, the database should contain the audit table and sequence, the support and reporting packages, and the permanent validation, auditing, cascade, capacity and maintenance triggers.

The final checks should demonstrate that:

- The project triggers are enabled.
- The relevant package specifications and bodies are valid.
- Enrollment audit records are generated when the audit trigger is enabled.
- The audit report can display changes and summarize insert, update and delete actions.
- Invalid student, enrollment, score and course operations are rejected with the expected application error codes.
- The baseline checks can be rerun to review grade consistency, capacity and student formatting.
- The temporary capacity experiment trigger has been dropped.
- The audit trigger has been re-enabled after the administration demonstration.

The actual output and object status shown by the Oracle database are the evidence of successful execution. Save the SQL output or screenshots requested by the lecturer as part of the submission evidence.

## 12. Files Included

```text
Assignment6/
├── 01_setup_and_baseline.sql
├── 02_trg_support_pkg.sql
├── 03_validation_triggers.sql
├── 04_audit_cascade_triggers.sql
├── 05_report_pkg_audit.sql
├── 06_go_live_test.sql
├── 07_trigger_management.sql
└── README.md
```

## 13. Conclusion

Assignment 6 brings together Oracle PL/SQL packages, row-level and statement-level triggers, sequences, audit storage, explicit and parameterized cursors, exception handling and transaction testing in one registration-database implementation.

The validation triggers help protect student, course and enrollment data. The audit trigger provides a record of enrollment changes, while the reporting package makes academic and audit information easier to review. The integrated tests and final administration checks provide a structured way to verify that the database objects behave as intended and remain in the required enabled or valid state.

The implementation is designed to work with the existing registration schema and supporting objects from the earlier assignment. Successful completion should therefore be demonstrated by running the scripts in order and retaining the actual Oracle execution output as evidence.


**NAMES:MUGABE Alexis**
**ID:20251SEN154**
**COURSE:DATABASE DEVELOPMENT WITH SQL/PL**

