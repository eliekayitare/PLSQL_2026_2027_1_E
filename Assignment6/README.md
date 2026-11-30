# ASSIGNMENT 6: GUARDING THE REGISTRAR DATA – TRIGGERS

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Emerance Himbazwe
**Student ID:** 28769
**Branch:** `28769_emerance_himbazwe_assignment6`

---

## 1. Project Overview

This assignment focuses on protecting the Registrar database using Oracle PL/SQL triggers.

The main objective was to implement database-level rules that automatically validate data, protect existing records, maintain enrollment capacity, record changes in an audit table, and prevent unauthorized operations during maintenance mode.

The solution uses a support package and several triggers that work together to enforce the business rules directly in the database.

The assignment also includes an audit reporting package and Go-Live tests to verify the behavior of the implemented database objects.

## 2. Project Structure

The Assignment6 folder contains the following files:

```text
Assignment6/
│
├── 01_setup_and_baseline.sql
├── 02_trg_support_pkg.sql
├── 03_validation_triggers.sql
├── 04_audit_cascade_triggers.sql
├── 05_report_pkg_audit.sql
├── 06_go_live_test.sql
├── 07_trigger_management.sql
├── README.md
└── 28769_emerance_himbazwe_assignment6.pdf
```

Each SQL file represents a different phase of the assignment.

- `01_setup_and_baseline.sql` creates the audit table and sequence and checks the original database data.
- `02_trg_support_pkg.sql` creates the support package containing constants and reusable functions.
- `03_validation_triggers.sql` creates the validation and protection triggers.
- `04_audit_cascade_triggers.sql` creates the audit, cascade, capacity, and maintenance triggers.
- `05_report_pkg_audit.sql` creates the audit reporting package.
- `06_go_live_test.sql` contains the Go-Live tests.
- `07_trigger_management.sql` verifies trigger management and database object status.
- `README.md` explains the implementation, design decisions, challenges, and lessons learned.
- `28769_emerance_himbazwe_assignment6.pdf` contains the assignment report and supporting evidence.

## 3. How the Triggers Work Together

The triggers work together to protect the Registrar database at different stages of a database operation.

The support package, `TRG_SUPPORT_PKG`, provides reusable constants and functions used by the triggers. This avoids repeating error codes and common logic throughout the implementation.

The triggers are responsible for enforcing the business rules:

### 3.1 Student Validation

`trg_students_validate` enforces R1.

It validates student information before a student record is inserted or updated. It ensures that student details follow the required formatting and validation rules.

### 3.2 Enrollment Validation

`trg_enrollments_before_insert` enforces R2, R3, and R11.

It checks enrollment information before a new enrollment is inserted. It validates the student, checks whether the student is active, and applies the GPA requirement for the relevant 500-level course.

### 3.3 Score Validation

`trg_enrollments_score` enforces R5 and R6.

It validates scores, rounds valid scores according to the assignment rules, and calculates the corresponding letter grade. It also prevents a grade from being changed independently when the score has not changed.

### 3.4 Course Protection

`trg_courses_protect` enforces R9.

It protects courses that are still being used by existing enrollment records and prevents their deletion when the required conditions are not satisfied.

### 3.5 Enrollment Auditing

`trg_enrollments_audit` enforces R7.

It records enrollment INSERT, UPDATE, and DELETE operations in the `ENROLLMENT_AUDIT` table.

The audit records include information such as the enrollment ID, student ID, course ID, action performed, old and new values, the database user, and the time of the change.

### 3.6 Student Status Cascade

`trg_students_status_cascade` enforces R8.

When a student's status changes from Active to another status, the trigger updates the student's Active enrollments to Dropped.

The trigger uses a condition to ensure that the cascade happens only when the student's status changes from Active to a different status.

### 3.7 Enrollment Capacity

`trg_enrollments_capacity` enforces R4.

It checks course enrollment capacity after an INSERT or UPDATE statement has finished processing its rows.

It prevents the database from keeping enrollment changes that would cause a course to exceed its permitted capacity.

### 3.8 Maintenance Mode

`trg_enrollments_maintenance` enforces R10.

It checks whether maintenance mode is enabled before INSERT, UPDATE, or DELETE operations on the ENROLLMENTS table.

When maintenance mode is active, the trigger rejects the operation using the maintenance error code.

## 4. Order in Which Triggers Fire During an INSERT on ENROLLMENTS

When a new enrollment is inserted, the triggers work in the following general sequence:

1. **Maintenance statement-level trigger:** `trg_enrollments_maintenance` runs before the INSERT statement processes its rows. If maintenance mode is enabled, the operation is rejected.

2. **Before-row validation triggers:** The applicable BEFORE EACH ROW triggers run for each inserted row. These include `trg_enrollments_before_insert` and `trg_enrollments_score`.

3. **Enrollment row insertion:** If the applicable validations succeed, the enrollment row is inserted.

4. **After-row audit trigger:** `trg_enrollments_audit` runs after the row operation and records the INSERT in the audit table.

5. **Capacity statement-level trigger:** `trg_enrollments_capacity` runs after the INSERT statement has finished processing its rows. It checks whether the resulting course enrollment counts exceed the permitted capacity.

An important point is that Oracle does not guarantee the execution order of separate triggers with the same timing and event unless an explicit ordering relationship is defined. Therefore, the two BEFORE EACH ROW triggers should not be assumed to execute in a particular order.

If a validation or capacity check fails, the relevant database statement is rejected. The database does not keep the unsuccessful enrollment change.

## 5. Phase 0: Setup and Baseline

The first phase prepared the database for the assignment and checked the original data before implementing the triggers.

The `ENROLLMENT_AUDIT` table and its sequence were created to store enrollment changes.

The baseline checks examined:

- The number of existing students and enrollments.
- Enrollment statuses and scores.
- Course enrollment capacity.
- Student information formatting.
- Differences between stored grades and calculated grades.

The original database contained:

- 50 students.
- 75 enrollment records.
- 75 enrollments with scores.
- 75 enrollment records with NULL status values.

The baseline checks also identified one grade mismatch.

Enrollment 9 belonged to Henry Mugisha in course CS402. The stored grade was C, while the calculated grade for the score of 69 was D.

This baseline was important because it provided a way to compare the database before and after implementing the triggers.

## 6. Phase 1: Support Package

The `TRG_SUPPORT_PKG` package provides reusable constants and functions for the triggers.

The package contains error codes for different validation failures:

| Error code | Meaning |
|---|---|
| -20101 | Invalid student |
| -20102 | Student not active |
| -20103 | Course full |
| -20104 | Invalid score |
| -20105 | Grade change |
| -20106 | Course in use |
| -20107 | Capacity too low |
| -20108 | Maintenance mode |
| -20109 | GPA too low |

The package also provides reusable functions such as score rounding, letter-grade calculation, student-name handling, currency formatting, and seat calculations.

Using a support package makes the triggers easier to maintain because common logic and error codes are defined in one place.

## 7. Phase 2: Validation and Protection Triggers

Phase 2 implemented the triggers responsible for student validation, enrollment validation, score validation, and course protection.

The triggers created were:

- `trg_students_validate`
- `trg_enrollments_before_insert`
- `trg_enrollments_score`
- `trg_courses_protect`

These triggers enforce R1, R2, R3, R5, R6, R9, and R11.

The tests checked valid and invalid student information, enrollment defaults, inactive students, score rounding, invalid scores, grade changes, and the GPA requirement.

The triggers were compiled and checked to ensure that they were valid and enabled.

## 8. Phase 3: Audit, Cascade, Capacity, and Maintenance Triggers

Phase 3 added the triggers responsible for auditing enrollment changes, cascading student status changes, checking enrollment capacity, and enforcing maintenance mode.

The triggers created were:

- `trg_enrollments_audit`
- `trg_students_status_cascade`
- `trg_enrollments_capacity`
- `trg_enrollments_maintenance`

These triggers enforce R4, R7, R8, and R10.

### Question 1: Why did the initial capacity check cause a mutating-table error?

The first capacity-check approach placed the capacity query inside a row-level trigger on the ENROLLMENTS table.

When a row-level trigger fires, Oracle may prevent that trigger from querying the same table that is currently being modified. This can result in the mutating-table error, ORA-04091.

The problem occurs because the table is still being changed by the current SQL statement, so Oracle does not allow the row-level trigger to query it in that way.

The solution was to move the capacity check into the statement-level trigger `trg_enrollments_capacity`.

An AFTER STATEMENT trigger runs after the statement has finished processing its rows. At that point, the trigger can query the ENROLLMENTS table to calculate the resulting enrollment counts.

This approach avoids the mutating-table problem and checks the final result of the statement rather than checking the table while individual rows are still being processed.

## 9. Phase 4: Audit Reporting Package

The `REPORT_PKG` package provides functionality for reporting enrollment audit information.

It uses the `ENROLLMENT_AUDIT` table to summarize recorded INSERT, UPDATE, and DELETE operations.

The audit testing used enrollment 99001 for Alice Uwase in course CS202.

The test performed:

- One INSERT.
- Two UPDATE operations.
- One DELETE.

The audit report was used to verify that these operations were recorded.

The audit table provides a history of enrollment changes and helps the Registrar identify what operations were performed.

## 10. Phase 5: Go-Live Testing

Phase 5 tested the database rules using plain SQL rather than relying on the earlier application package.

The Go-Live tests covered the implemented requirements from G1 to G18.

Each test used an inner PL/SQL block to capture and compare the expected error codes where applicable.

### 10.1 G1 – Grade Recalculation

- **Expected:** 71 rows updated and zero grade mismatches.
- **Actual:** 75 rows were updated.
- **Result:** Difference from the expected row count.

The mismatch check reported zero during this test. However, the final baseline check still identified the original grade mismatch at enrollment 9. A separate update of enrollment 9 caused the score trigger to recalculate its grade as D. The transaction was rolled back, restoring the original stored grade.

### 10.2 G2 – Student Formatting

- **Expected:** Student information should be normalized.
- **Actual:** PASS.
- The tested student information was stored as Jane, Doe, jane.doe@email.com, and Active.

### 10.3 G3 – Invalid Email

- **Expected:** Error -20101.
- **Actual:** PASS.
- The invalid email was rejected.

### 10.4 G4 – Invalid Student Status

- **Expected:** Error -20101.
- **Actual:** PASS.
- The invalid student status was rejected.

### 10.5 G5 – Enrollment Defaults

- **Expected:** The enrollment date and status should receive their default values.
- **Actual:** PASS.
- The new enrollment received the current date and Active status.

### 10.6 G6 – GPA Requirement

- **Expected:** Error -20109 for a student who did not satisfy the GPA requirement.
- **Actual:** The enrollment was accepted.
- **Result:** Difference from the expected result.

The tested student, student 1016, had a GPA of 3.9. Therefore, the expected low-GPA rejection did not occur.

### 10.7 G7 – Student Status Cascade

- **Expected:** One Active enrollment should change to Dropped.
- **Actual:** Zero enrollments changed.
- **Result:** Difference from the expected result.

The tested enrollment, enrollment 49 for student 1049, had a NULL status rather than Active. Therefore, it did not satisfy the condition required for the cascade trigger.

### 10.8 G8 – Inactive Student

- **Expected:** Error -20102.
- **Actual:** PASS.
- The enrollment for an inactive student was rejected.

### 10.9 G9 – Course Capacity Update

- **Expected:** The capacity update to 3 should be allowed.
- **Actual:** The update was allowed.
- **Result:** Difference from the expected test scenario.

Course 115 had zero Active enrollments, which affected the capacity test condition.

### 10.10 G10 – Full Course

- **Expected:** Error -20103.
- **Actual:** The enrollment was accepted.
- **Result:** Difference from the expected result.

Course 115 was not full because it had zero Active enrollments during the test.

### 10.11 G11 – Capacity Too Low

- **Expected:** Error -20107.
- **Actual:** The capacity update was allowed.
- **Result:** Difference from the expected result.

The course's Active enrollment count was zero, so the expected capacity rejection did not occur.

### 10.12 G12 – Score Rounding and Grade Calculation

- **Expected:** Score 87.3 should be rounded to 87.5 and receive grade B.
- **Actual:** PASS.
- The score was stored as 87.5 and the calculated grade was B.

### 10.13 G13 – Invalid Score

- **Expected:** Error -20104.
- **Actual:** PASS.
- The invalid score of 105 was rejected.

### 10.14 G14 – Grade Change Without Score Change

- **Expected:** Error -20105.
- **Actual:** PASS.
- An independent grade change without a corresponding score change was rejected.

### 10.15 G15 – Delete Course in Use

- **Expected:** Error -20106.
- **Actual:** PASS.
- Deleting a course that was still referenced by enrollment records was rejected.

### 10.16 G16 – Maintenance Mode

- **Expected:** Error -20108.
- **Actual:** PASS.
- Enrollment operations were rejected while maintenance mode was enabled.

### 10.17 G17 – Audit Verification

- **Expected:** One INSERT, 73 UPDATE operations, and zero DELETE operations.
- **Actual:** Three INSERT operations, 76 UPDATE operations, and zero DELETE operations.
- **Result:** Difference from the expected audit counts.

The actual counts included the successful enrollment operations performed during the Go-Live tests and the 75-row update performed in G1.

### 10.18 G18 – Rollback Verification

- **Expected:** 75 enrollments, 50 students, course 115 capacity restored to 35, and no audit rows from the Go-Live transaction.
- **Actual:** 75 enrollments, 50 students, and course 115 capacity restored to 40. Four earlier audit records remained.
- **Result:** Difference from the expected capacity and audit expectations.

The rollback restored the enrollment count, student count, and original course capacity. The four audit records were created during earlier Phase 4 testing and existed before the Go-Live transaction. Therefore, they were not removed by the Go-Live rollback.

## 11. Phase 5.2: Trigger Management and Final Verification

The trigger management phase tested the effect of disabling and enabling the audit trigger.

The test performed the following operations:

1. Checked the audit record count before disabling the trigger.
2. Disabled `trg_enrollments_audit`.
3. Updated an enrollment record.
4. Checked the audit record count again.
5. Rolled back the update.
6. Enabled the audit trigger again.
7. Verified that the triggers were enabled.

The audit count was 4 before the test and remained 4 afterward. This confirmed that the disabled audit trigger did not record the test update.

The update was rolled back, and the audit trigger was enabled again.

The final trigger verification showed that all ten relevant triggers were ENABLED.

The package verification also showed that the package specifications and bodies that were expected to exist were VALID.

The final baseline checks still reported:

- One grade mismatch.
- Zero capacity violations.
- Zero student formatting violations.

## 12. Question 2: Why Is Trigger Management Separate from the Go-Live Test?

`ALTER TRIGGER` is a Data Definition Language (DDL) statement.

In Oracle, DDL statements cause an implicit commit before execution and, when successful, another implicit commit afterward.

This means that using `ALTER TRIGGER` during a test transaction can affect uncommitted changes. Those changes may be committed before the trigger-management statement runs.

For this reason, trigger management was kept separate from the Go-Live testing transaction.

The Go-Live test needs to control its changes and roll them back at the end to prove that the database returns to its original state.

Keeping trigger management in a separate script avoids interfering with that transaction and makes the test results easier to understand.

## 13. Question 3: Which Assignment 5 Package Checks Are Redundant?

The triggers introduced in this assignment enforce several rules directly at the database level.

For example:

- R3 checks whether a student is active before allowing an enrollment.
- R4 checks whether a course has exceeded its enrollment capacity.
- R11 checks the GPA requirement for the relevant 500-level courses.

If the `registrar_pkg` package from Assignment 5 performs these same checks, those checks may be redundant because the database triggers already enforce the rules.

However, removing every check from the package would not necessarily be a good design decision.

The package may still need to provide user-friendly validation messages or perform application-level checks before attempting a database operation.

The important distinction is that the database triggers provide the final enforcement. This protects the data even when changes are made outside the package.

Keeping duplicate business-rule logic in multiple places can create maintenance problems if one implementation is changed and another is not.

Therefore, checks that are fully enforced by the triggers can be simplified or removed from the package where appropriate, while useful application-level validation and user feedback can remain.

## 14. Design Decisions

Several design decisions were made during the implementation.

### 14.1 Using a Support Package

The support package centralizes error codes and reusable functions. This reduces duplication and makes the trigger code easier to maintain.

### 14.2 Using Row-Level Triggers for Individual Records

Row-level triggers are suitable for validations that must be performed on individual student, course, or enrollment records.

They allow the database to inspect and validate the values of the row being inserted or updated.

### 14.3 Using a Statement-Level Trigger for Capacity

The capacity check was implemented as an AFTER STATEMENT trigger because querying the ENROLLMENTS table from a row-level trigger on the same table caused the mutating-table problem.

The statement-level approach allows the trigger to inspect the final result after the statement has processed its rows.

### 14.4 Separating Audit Logic

The audit trigger is responsible for recording enrollment changes, while the reporting package is responsible for displaying audit information.

This separation keeps the responsibilities of auditing and reporting distinct.

### 14.5 Keeping Trigger Management Separate

Trigger management was placed in a separate script because DDL operations can affect transaction behavior.

This keeps the Go-Live test focused on testing the business rules and verifying rollback.

## 15. Lessons Learned and Challenges

This assignment helped me understand how database triggers can enforce business rules automatically.

Some important lessons from the implementation include:

- **Triggers enforce database rules:** They protect data even when a user performs an operation outside the application package.
- **Row-level and statement-level triggers have different purposes:** Row-level triggers handle individual records, while statement-level triggers can handle checks that depend on the completed statement.
- **Mutating-table errors matter:** Querying a table from its own row-level trigger can cause ORA-04091. Moving the capacity check to an AFTER STATEMENT trigger solved this problem.
- **Audit triggers provide accountability:** They make it possible to identify INSERT, UPDATE, and DELETE operations.
- **Transactions are important:** COMMIT and ROLLBACK determine whether changes remain in the database.
- **DDL affects transactions:** Commands such as ALTER TRIGGER can cause implicit commits, so they should be considered carefully when designing test scripts.
- **Test data matters:** Some tests produced different results because the original database values did not match the assumptions made by the test scenarios.
- **Baseline checks are useful:** They help identify existing database conditions and distinguish original data problems from problems introduced by new code.
- **Database object verification matters:** Checking whether triggers and packages are VALID and ENABLED helps confirm that the implementation is ready for testing.

One of the main challenges was handling the mutating-table error during the capacity check. Another challenge was understanding why some Go-Live tests produced different results from their expected outcomes. Investigating the original data helped explain these differences.

## 16. Conclusion

Assignment 6 demonstrated how PL/SQL triggers can protect the Registrar database by enforcing validation rules, controlling enrollment capacity, recording changes, cascading student status updates, and restricting operations during maintenance mode.

The support package provided reusable logic, the triggers enforced database rules, and the reporting package made it possible to examine audit records.

The Go-Live tests also demonstrated the importance of understanding existing data, transaction behavior, trigger timing, and database object status.

Overall, the assignment provided practical experience in designing, implementing, testing, and managing database triggers in Oracle PL/SQL.