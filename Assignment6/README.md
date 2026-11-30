# INSY 8311 – Database Development with PL/SQL
# Assignment 6: Guarding the Registrar Data – Triggers

**Author:** ISARO ROXANE  
**Student ID:** 28762  
**Schema:** LECTURER  
**Database:** XEPDB1  
**Branch:** `28762_Isaro_Rubagumya_Roxane_assignment6`

---

## 1. Project Overview

This assignment improves the Registrar database by introducing database triggers to protect data integrity, enforce business rules, maintain audit records, and prevent invalid operations.

The solution builds on the packages developed in Assignment 5. It uses a support package for centralized error handling and maintenance mode, validation triggers for students, enrollments and courses, audit and cascade triggers, and a reporting package for enrollment audit history.

The triggers enforce rules at database level, meaning the rules apply whether data changes come from PL/SQL packages or direct SQL statements.

## 2. Project Files

The Assignment 6 folder contains the following SQL scripts:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Prepares the database and records baseline results. |
| `02_trg_support_pkg.sql` | Creates the trigger support package, error constants and maintenance-mode controls. |
| `03_validation_triggers.sql` | Creates student, enrollment, score and course validation triggers. |
| `04_audit_cascade_triggers.sql` | Creates enrollment audit, student-status cascade, capacity enforcement and maintenance protection triggers. |
| `05_report_pkg_audit.sql` | Extends `REPORT_PKG` with the audit report procedure. |
| `06_go_live_test.sql` | Runs the complete Go-Live test suite. |
| `07_trigger_management.sql` | Tests trigger disabling, re-enabling and final database status. |

The folder also contains this README and the Assignment 6 screenshots.

## 3. Phase 0 – Setup and Baseline

The initial database state was checked before implementing the triggers.

The three baseline queries returned:

| Baseline check | Actual result |
|---|---:|
| Grade mismatches | 13 rows |
| Course capacity overruns | 0 rows |
| Student formatting errors | 0 rows |

The initial database contained 50 students and 75 enrollments. Course 115 (ENG101) had a maximum capacity of 35 students. The audit table initially contained 0 rows.

The empty capacity and formatting results mean that no problems were found by those two checks in the original data.

## 4. Phase 1 – Trigger Support Package

Created `TRG_SUPPORT_PKG` to centralize trigger error handling and maintenance-mode management.

The package provides:

- `RAISE_ERROR` for consistent application errors.
- `SET_MAINTENANCE_MODE` to enable or disable maintenance mode.
- `IS_MAINTENANCE_MODE` to check the current maintenance state.
- Centralized error codes for invalid students, inactive students, full courses, invalid scores, grade changes, course deletion, capacity reduction, maintenance mode and GPA requirements.

The maintenance-mode flag is private to the package and is initialized to FALSE.

The package compiled successfully and its tests passed.

## 5. Phase 2 – Validation Triggers

Four row-level validation triggers were implemented:

1. `TRG_STUDENTS_VALIDATE` – formats student names and emails, applies the default status and validates student information.
2. `TRG_ENROLLMENTS_BEFORE_INSERT` – applies enrollment defaults and checks student eligibility and GPA requirements.
3. `TRG_ENROLLMENTS_SCORE` – validates scores, rounds scores and calculates letter grades using `REG_UTIL_PKG`.
4. `TRG_COURSES_PROTECT` – prevents course deletion when enrollments exist and prevents capacity from being reduced below the active enrollment count.

All four triggers compiled successfully, and the validation tests passed.

## 6. Phase 3 – Audit, Cascade and Statement-Level Triggers

Four additional triggers were implemented:

1. `TRG_ENROLLMENTS_AUDIT` – records enrollment INSERT, UPDATE and DELETE operations in `ENROLLMENT_AUDIT`.
2. `TRG_STUDENTS_STATUS_CASCADE` – changes a student's active enrollments to Dropped when the student's status changes from Active to a non-active status.
3. `TRG_ENROLLMENTS_CAPACITY` – checks course capacity after an INSERT or status UPDATE statement.
4. `TRG_ENROLLMENTS_MAINTENANCE` – blocks enrollment INSERT, UPDATE and DELETE operations while maintenance mode is enabled.

The audit, cascade, capacity and maintenance tests passed. Test transactions were rolled back to preserve the baseline data.

### 6.1 Mutating-Table Error and Statement-Level Solution

A row-level trigger executes once for each affected row. During an INSERT, UPDATE or DELETE on a table, Oracle restricts a row-level trigger from querying the same table currently being modified.

To demonstrate this problem, a temporary trigger named `TRG_CAPACITY_ROW_TEST` was created. It attempted to query the `ENROLLMENTS` table from a BEFORE INSERT FOR EACH ROW trigger.

When the test INSERT was executed, Oracle returned:

`ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`

The demonstration produced the expected mutating-table error. The temporary trigger was subsequently confirmed absent from the schema.

The capacity validation was implemented using the statement-level trigger `TRG_ENROLLMENTS_CAPACITY`.

A statement-level trigger executes after the entire SQL statement has completed, rather than once for each affected row. Therefore, it can query the final state of the `ENROLLMENTS` table without causing the row-level mutating-table restriction.

The trigger groups active enrollments by course and compares the number of active enrollments with each course's maximum capacity. If a course exceeds its capacity, the trigger raises the centralized course-full error.

This approach supports multi-row statements and avoids querying the mutating table from a row-level trigger.

**Evidence:** `Phase_3_Readme_Mutating_Table_Error.png`

### 6.2 Trigger Execution Order During an Enrollment INSERT

When an INSERT statement is executed on the ENROLLMENTS table, the triggers participate at different timing points:

1. `TRG_ENROLLMENTS_MAINTENANCE` runs BEFORE STATEMENT and checks whether maintenance mode is enabled. If maintenance mode is ON, the statement is rejected.
2. The BEFORE EACH ROW triggers execute for the new enrollment. `TRG_ENROLLMENTS_BEFORE_INSERT` applies enrollment defaults and checks student eligibility and GPA requirements. `TRG_ENROLLMENTS_SCORE` validates the score and derives the grade when applicable.
3. If the BEFORE ROW validations succeed, Oracle inserts the enrollment row.
4. `TRG_ENROLLMENTS_AUDIT` runs AFTER EACH ROW and records the INSERT operation in `ENROLLMENT_AUDIT`.
5. `TRG_ENROLLMENTS_CAPACITY` runs AFTER STATEMENT and checks whether any course has exceeded its maximum capacity. If a course is over capacity, it raises an error and the statement is undone, including its audit insert.

The two BEFORE ROW triggers are both part of the validation process. This implementation does not rely on a particular execution order between them.

The student-status cascade trigger is not part of an ordinary enrollment INSERT. It runs when a student's status changes from Active to a non-active status.

## 7. Phase 4 – Audit Reporting

The existing `REPORT_PKG` was extended with the procedure `AUDIT_REPORT`.

The procedure:

- Displays enrollment audit history from a specified timestamp.
- Uses an explicitly opened, fetched and closed outer cursor.
- Uses a parameterized inner cursor.
- Processes audit records using a cursor FOR loop.
- Displays audit records chronologically.
- Counts INSERT, UPDATE and DELETE actions using CASE.

Existing Assignment 5 reporting functionality was retained.

The package specification and body compiled successfully, and the audit report test displayed the expected audit information.

## 8. Phase 5 – Go-Live Testing

The Go-Live script tested the complete trigger implementation using plain SQL statements rather than the Registrar package procedures.

Each test was placed in its own inner block. Tests expecting errors compared SQLCODE with the matching constant in `TRG_SUPPORT_PKG`.

All tests were executed in one transaction. The audit report was generated before the transaction was rolled back.

### 8.1 Go-Live Results

| Test | Expected result | Actual result |
|---|---|---|
| G1 | 71 rows updated; grade mismatches become 0 | 71 rows updated. Grade mismatches reduced from 13 to 0 during the test. PASS. |
| G2 | Student stored as Jane / Doe / jane.doe@email.com / Active | Student stored as Jane / Doe / jane.doe@email.com / Active. PASS. |
| G3 | -20101 – invalid student | Invalid email rejected with -20101. PASS. |
| G4 | -20101 – invalid student | Invalid status Expelled rejected with -20101. PASS. |
| G5 | Enrollment inserted with today's date and status Active | Enrollment for student 1010 and course 103 inserted. Generated enrollment ID was 101 in this test run. Date and status defaults were applied. PASS. |
| G6 | -20109 – GPA too low | Enrollment rejected with -20109. PASS. |
| G7 | 1 enrollment set to Dropped | Changing student 1049 to Suspended changed 1 Active enrollment to Dropped. PASS. |
| G8 | -20102 – student not Active | Enrollment rejected with -20102. PASS. |
| G9 | Allowed (3 Active enrollments) | Course 115 capacity was reduced to 3, matching its 3 Active enrollments. PASS. |
| G10 | -20103 – course full; insert undone | Enrollment rejected with -20103. Insert was prevented. PASS. |
| G11 | -20107 – capacity too low | Reducing course 115 capacity to 2 was rejected with -20107. PASS. |
| G12 | Stored as 87.5, grade B | Score 87.3 was rounded to 87.5 and the derived grade was B. PASS. |
| G13 | -20104 – invalid score | Score 105 was rejected with -20104. PASS. |
| G14 | -20105 – independent grade change | Independent grade change was rejected with -20105. PASS. |
| G15 | -20106 – course in use | Deletion of course 101 was rejected with -20106. PASS. |
| G16 | -20108 – maintenance mode | Deletion of enrollment 75 was blocked while maintenance mode was ON, with -20108. Maintenance mode was turned OFF afterward. PASS. |
| G17 | I = 1, U = 73, D = 0 | Audit counts were 1 INSERT, 73 UPDATE and 0 DELETE. PASS. |
| G18 | 75 enrollments, 50 students, course 115 back to 35 seats, no audit rows | After ROLLBACK: 75 enrollments, 50 students, course 115 capacity 35 and 0 audit rows. Baseline restored. PASS. |

For G12, the stored score and grade were also checked in the separate score-rounding test evidence.

### 8.2 Final Database Verification

After rollback, the database returned to its expected baseline:

| Item | Final result |
|---|---:|
| Students | 50 |
| Enrollments | 75 |
| Course 115 capacity | 35 |
| Audit records | 0 |
| Student 1049 status | Active |
| Maintenance mode | OFF |
| Grade mismatches | 13 |

The 13 grade mismatches returned after rollback because G1 repaired them only inside the test transaction. The rollback restored the original data.

## 9. Phase 5.2 – Trigger Management

The trigger management script verified that all eight required Assignment 6 triggers were enabled.

It also tested disabling and re-enabling `TRG_ENROLLMENTS_AUDIT`.

While the audit trigger was disabled, an enrollment update did not generate an audit record. After the trigger was re-enabled, its status was confirmed as ENABLED.

Final verification confirmed:

- All eight Assignment 6 triggers were ENABLED.
- The relevant package objects were VALID.
- The targeted compilation-error query for Assignment 6 objects returned no rows.
- The database baseline was preserved.

The schema also contained a pre-existing trigger named `TRG_UPDATE_SALARY`. It was not part of Assignment 6 and was left unchanged.

## 10. Why ALTER TRIGGER Is Not Used in Go-Live Transactions

`ALTER TRIGGER` is a Data Definition Language (DDL) statement.

Oracle performs an implicit COMMIT before executing DDL and commits after successful DDL execution. Therefore, using `ALTER TRIGGER` during a Go-Live test could commit earlier test changes that were expected to be rolled back.

For this reason, trigger management operations were kept in the separate `07_trigger_management.sql` script rather than mixed into the Go-Live transaction tests.

The Go-Live tests use transaction rollback to restore the database after testing. Separating DDL operations from those tests protects the intended rollback behavior.

## 11. Redundant Checks in REGISTRAR_PKG

The Assignment 5 `REGISTRAR_PKG` contains a private function named `CAN_ENROLL`, which checks whether a student can enroll in a course.

After implementing Assignment 6 triggers, some package checks overlap with database-level validation.

### R3 – Only Active Students May Enroll

The original package checks whether the student's status is Active. Assignment 6 also enforces this rule through `TRG_ENROLLMENTS_BEFORE_INSERT`.

The package check can be retained to provide an early rejection message, while the trigger guarantees database-level enforcement.

### R4 – Active Enrollments Must Not Exceed Course Capacity

The original package uses `REG_UTIL_PKG.SEATS_LEFT` to check whether a course has available seats.

Assignment 6 implements this protection through `TRG_ENROLLMENTS_CAPACITY`, which checks active enrollment counts after the SQL statement completes.

The package check overlaps with the trigger and can be retained for early feedback. The trigger remains necessary because it protects the database against direct SQL operations and multi-row statements.

### R11 – 500-Level Courses Require a GPA of at Least 3.0

The original package checks whether a student's GPA meets the minimum requirement before enrolling in a 500-level course.

Assignment 6 enforces the same requirement through `TRG_ENROLLMENTS_BEFORE_INSERT`.

The package check can remain for early validation, while the trigger provides final database-level protection.

### Other Package Checks

The duplicate-enrollment check in `CAN_ENROLL` is separate from R3, R4 and R11. The Assignment 6 trigger implementation does not add a duplicate-enrollment rule, so this check is not one of the three newly trigger-enforced rules and should be retained.

### Recommendation

The overlapping package checks should generally be retained because they provide user-friendly messages and prevent unnecessary database operations. The triggers should also remain because they enforce the rules regardless of whether an operation is performed through `REGISTRAR_PKG` or direct SQL.

This approach preserves the existing package functionality while strengthening database integrity through triggers.

## 12. Lessons Learned and Challenges

During this assignment, I learned that row-level and statement-level triggers have different responsibilities. The mutating-table test helped me understand why a row-level trigger cannot query the table it is currently modifying and why the capacity check belongs in an AFTER STATEMENT trigger.

I also learned how an audit trigger can preserve a record of changes and how a student-status update can cause related enrollment updates that are themselves audited.

Centralizing error codes and maintenance mode in `TRG_SUPPORT_PKG` made the trigger logic more consistent.

One important testing lesson was to use a single transaction for the Go-Live tests and roll it back after checking the results. This allowed me to test the rules without leaving test records in the original database.

I also learned that trigger-management DDL must be kept separate because DDL can commit pending transaction work.

## 13. Conclusion

Assignment 6 successfully implemented database triggers to improve the integrity and protection of the Registrar database.

The completed solution includes validation triggers, audit logging, student-status cascade behavior, statement-level capacity enforcement, maintenance-mode protection and audit reporting.

The Go-Live tests passed, the test transaction was rolled back, all eight required triggers were verified as enabled, package objects were valid, and the targeted compilation-error check returned no errors.

The final database baseline was preserved after testing.