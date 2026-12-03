# ASSIGNMENT 6 – GUARDING THE REGISTRAR DATA WITH TRIGGERS

**Course:** INSY 8311 – Database Development with PL/SQL  
**Project:** AUCA Registrar Module  
**Database:** Oracle  
**Language:** PL/SQL  

---

## 1. Introduction

This assignment focuses on adding database triggers to the AUCA Registrar Module. The triggers help enforce important data rules automatically whenever records are inserted, updated, or deleted.

The assignment uses the existing registrar tables, including `STUDENTS`, `COURSES`, and `ENROLLMENTS`. It also introduces an enrollment audit table to keep a record of changes made to enrollment data.

## 2. Assignment Phases and Files

| Phase | File | Description |
|---|---|---|
| Phase 0 | `01_setup_and_baseline.sql` | Prepares the audit table and sequence and checks the initial database state. |
| Phase 1 | `02_trg_support_pkg.sql` | Creates `TRG_SUPPORT_PKG` for shared error codes, error handling, and maintenance mode. |
| Phase 2 | `03_validation_triggers.sql` | Creates validation triggers for students, enrollments, scores, and grades. |
| Phase 3 | `04_audit_cascade_triggers.sql` | Adds audit, capacity, maintenance, course-protection, and student-status cascade triggers. |
| Phase 4 | `05_report_pkg_audit.sql` | Creates or extends `REPORT_PKG` with an enrollment audit report. |
| Phase 5.1 | `06_go_live_test.sql` | Runs the G1–G18 integration tests. |
| Phase 5.2 | `07_trigger_management.sql` | Tests trigger disabling and enabling, then validates objects and baseline data rules. |

## 3. Main Rules Enforced

The triggers enforce the following rules:

- Student names are formatted consistently.
- Email addresses are validated and stored in lowercase.
- Student status is restricted to permitted values.
- New students receive a default status.
- New enrollments receive default dates and status values.
- Only active students can enroll in courses.
- Active enrollments cannot exceed course capacity.
- Scores must be within the permitted range and are rounded to the nearest 0.5.
- Letter grades are determined automatically from scores.
- Grades cannot be changed independently of their scores.
- Enrollment insert, update, and delete actions are recorded in the audit table.
- Active enrollments are dropped when a student's status changes from Active.
- Courses with enrollments cannot be deleted.
- Course capacity cannot be reduced below the number of active enrollments.
- Maintenance mode blocks enrollment changes.
- Students must meet the GPA requirement for 500-level courses.

## 4. Support and Reporting Packages

### TRG_SUPPORT_PKG

This package provides shared error constants and an error-raising procedure used by the triggers. It also contains procedures and functions for enabling, disabling, and checking maintenance mode.

### REPORT_PKG

This package contains registrar reporting routines and the `audit_report` procedure. The audit report displays enrollment activity, including inserts, updates, and deletes.

## 5. Testing and Validation

### Phase 5.1 – Go-Live Integration Test

The G1–G18 integration tests checked the main rules implemented in the assignment, including:

- Student formatting and validation.
- Enrollment defaults and restrictions.
- GPA requirements.
- Student-status cascading.
- Course capacity protection.
- Score rounding and grade protection.
- Course deletion protection.
- Maintenance mode.
- Enrollment audit records.
- Transaction rollback.

The recorded test results showed the expected pass results for these cases. The final rollback restored the original test state:

- Students: 50
- Enrollments: 75
- Course 115 capacity: 35
- Audit records: 0

### Phase 5.2 – Trigger Management

The trigger-management test confirmed that:

- `TRG_ENROLLMENTS_AUDIT` could be disabled and enabled again.
- No new audit record was written while the audit trigger was disabled during the test update.
- The test update was rolled back.
- All eight assignment triggers were enabled after testing.
- `TRG_SUPPORT_PKG` and `REPORT_PKG`, including their package bodies, were valid.
- No compilation errors were reported.
- Course-capacity and student-formatting baseline checks returned no rows.

The first grade-mismatch baseline check returned 13 rows. Because of this, a grade-recalculation step was added to the corrected `07_trigger_management.sql` script before the final baseline checks.

**Final validation note:** Run the corrected script and confirm that the grade-mismatch query returns no rows before considering the final baseline validation complete.

## 6. How to Run the Scripts

1. Open Oracle SQL Developer.
2. Connect to the Oracle schema containing the registrar tables.
3. Open the SQL files in the correct order, starting from `01_setup_and_baseline.sql` and ending with `07_trigger_management.sql`.
4. Execute each script using **F5 (Run Script)**.
5. Review the Script Output after running each phase.

For the final phase, confirm that:

- All eight assignment triggers are enabled.
- The required packages and package bodies are valid.
- No compilation errors are reported.
- All three baseline checks return no rows.

## 7. Conclusion

This assignment demonstrates how database triggers can help protect registrar data automatically. It introduces data validation, enrollment auditing, course capacity protection, maintenance control, and automatic enrollment status updates.

The integration tests and trigger-management tests help verify that the implemented rules work correctly with the existing registrar database.
