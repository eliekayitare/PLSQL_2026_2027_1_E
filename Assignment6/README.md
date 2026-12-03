# Assignment 6 – Guarding Registrar Data with Triggers


**Student Name:** Mazimpaka Ikirezi Ora Lesly  
**Student ID:** 27802 
**Course:**  INSY 8311 – Database Development with PL/SQL   
**Assignment:** Assignment 6  
**Date:** 1 December 2026

---


## 1. Introduction

This assignment implements database triggers to protect Registrar data and maintain data consistency. The triggers automatically validate student information, control enrollment operations, protect course capacity, and record changes in an audit table.

## 2. Project Structure

The Assignment6 folder contains the following SQL scripts:

- `01_setup_and_baseline.sql` – Creates the audit table and sequence and checks the existing data.
- `02_trg_support_pkg.sql` – Defines error codes and maintenance mode procedures.
- `03_validation_triggers.sql` – Contains student, enrollment, score, and course validation triggers.
- `04_audit_cascade_triggers.sql` – Handles audit recording, student status changes, enrollment capacity, and maintenance mode.
- `05_report_pkg_audit.sql` – Contains the report package and audit report procedure.
- `06_go_live_test.sql` – Contains the Go-Live tests G1–G18.
- `07_trigger_management.sql` – Checks and enables the Assignment 6 triggers.

## 3. How the Triggers Work Together

The triggers work together to protect the Registrar database.

When a student is inserted or updated, `trg_students_validate` checks and formats the student's information.

When an enrollment is inserted, `trg_enrollments_before_insert` checks the student's status, course requirements, and default values. `trg_enrollments_score` validates scores and assigns grades.

The course protection trigger prevents deleting courses that are already in use or reducing their capacity below the number of active enrollments.

The audit trigger records enrollment INSERT, UPDATE, and DELETE operations. The student status cascade trigger changes active enrollments to Dropped when a student becomes inactive.

The capacity trigger checks course enrollment totals after a statement, while the maintenance trigger blocks enrollment changes when maintenance mode is enabled.

## 4. Trigger Firing Order for an Enrollment INSERT

When an enrollment is inserted, the following sequence takes place:

1. The maintenance trigger checks whether maintenance mode is enabled.
2. The before-insert trigger checks the student's status, GPA requirements, and default values.
3. The score trigger validates the score and calculates the grade when applicable.
4. The insert operation takes place.
5. The audit trigger records the new enrollment.
6. The after-statement capacity trigger checks whether the course capacity has been exceeded.

If a validation fails, Oracle rejects the statement and the corresponding error is raised.

## 5. Design Decisions

I used a support package to keep error codes and maintenance mode logic in one place.

I used statement-level validation for course capacity because checking the ENROLLMENTS table inside a row-level trigger can cause a mutating-table error.

I also used an audit table and sequence to record enrollment changes without manually entering audit IDs.

## 6. Challenges and Lessons Learned

One challenge was understanding the mutating-table problem.

During testing, I created a temporary row-level trigger that queried the ENROLLMENTS table while it was being modified. Oracle returned ORA-04091.

I solved this by using an AFTER STATEMENT trigger for the capacity check. This allowed the query to run after the statement had finished.

I also learned that Oracle DDL statements cause implicit commits. This means that running commands such as CREATE TABLE or ALTER TRIGGER can commit pending transaction changes. For this reason, I kept the Go-Live tests separate from DDL operations.

## 7. Assignment Questions

**1. What is the mutating-table problem?**

It occurs when a row-level trigger tries to read or modify the same table that is currently being changed. Oracle raises ORA-04091. I avoided this by moving the capacity check to an AFTER STATEMENT trigger.

**2. Why should DDL be avoided during Go-Live testing?**

Oracle automatically commits before and after DDL statements. This can commit test changes that were supposed to be rolled back. Therefore, DDL operations should be completed before running the Go-Live tests.

**3. Why are trigger checks needed if Assignment 5 already has similar checks?**

The triggers provide automatic protection at database level. They ensure that rules are applied even when data is changed through different SQL statements or applications. They provide an additional layer of protection instead of depending only on application procedures.

## 8. Go-Live Test Results

The Go-Live tests were executed to verify the trigger requirements.

Actual results:

| Test | Actual result |
|---|---|
| G1 | 72 rows updated |
| G2–G8 | Passed |
| G9 | Course capacity changed to 3 |
| G10–G16 | Passed |
| G17 | 1 insert, 74 updates, 0 deletes |
| G17 total | 75 audit records |
| G18 | Rollback completed |

After rollback, the verification queries returned:

- Total enrollments: 76
- Total students: 50
- Course 115 capacity: 35
- Total audit records: 0

The enrollment count was 76 instead of the expected 75. This was the actual result observed during testing and was not changed manually.

## 9. Trigger Management and Final Checks

I tested the trigger management script by temporarily disabling the enrollment audit trigger and updating an enrollment.

The update succeeded, but no audit record was created while the audit trigger was disabled. I then rolled back the update and enabled the audit trigger again.

The final checks showed:

- All eight Assignment 6 triggers were ENABLED.
- The support package and its body were VALID.
- All eight triggers were VALID.
- Audit records written while the audit trigger was disabled: 0.

The three final baseline queries returned no rows:

- Grade mismatches: 0
- Course capacity violations: 0
- Student formatting issues: 0

The initial baseline had 13 grade mismatches, 0 capacity violations, and 0 student formatting issues. The final grade mismatch check returned zero after the Go-Live score correction test.

## 10. Conclusion

This assignment helped me understand how database triggers can enforce business rules automatically, protect data, and maintain audit records. I also learned how trigger timing, statement-level validation, exception handling, and transaction management work together in Oracle PL/SQL.

