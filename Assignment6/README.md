# Assignment 6: Guarding the Registrar Data – Triggers

**Student Name:** Umwali Keza Kenia  
**Student ID:** 29079  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Database Management System:** Oracle Database  
**Pluggable Database:** XEPDB1  
**Schema:** LECTURER  
**Development Tools:** Oracle SQL Developer and Visual Studio Code  
**Git Branch:** `29079_umwali_keza_kenia_assignment6`

---

## 1. Project Overview

The purpose of this assignment was to improve the integrity, consistency and security of the Registrar database by implementing database triggers. The Registrar system manages students, courses and enrollments, so it is important to ensure that invalid information and unauthorized changes are prevented. Although stored procedures and packages can enforce business rules, database triggers provide an additional level of protection by automatically executing validation and other actions when database events occur.

In this assignment, I implemented row-level and statement-level triggers to validate student and enrollment information, protect course records, maintain enrollment audit history, enforce course capacity and support maintenance mode. I also extended the existing reporting package with an audit report procedure and performed Go-Live tests to verify that the implemented rules worked correctly.

## 2. Database Environment

The assignment was implemented using the following environment:

| Component | Details |
|---|---|
| Database Management System | Oracle Database |
| Pluggable Database | XEPDB1 |
| Schema | LECTURER |
| Programming Language | PL/SQL |
| SQL Development Tool | Oracle SQL Developer |
| Code Editor | Visual Studio Code |
| Version Control | Git and GitHub |
| Assignment Branch | `29079_umwali_keza_kenia_assignment6` |

All database scripts were executed using the `LECTURER` schema connected to the `XEPDB1` pluggable database.

## 3. Project Structure

The assignment files are organized into numbered SQL scripts so that they can be executed in the correct sequence on a fresh lab database.

```text
Assignment6/
├── 01_setup_and_baseline.sql
├── 02_trigger_support_pkg.sql
├── 03_row_level_triggers.sql
├── 04_audit_cascade_triggers.sql
├── 05_report_pkg_audit.sql
├── 06_go_live_test.sql
├── 07_trigger_management.sql
├── README.md
└── 29079_umwali_keza_kenia_assignment6.pdf
```

### Description of the scripts

| Script | Description |
|---|---|
| `01_setup_and_baseline.sql` | Prepares the assignment environment and checks the original database condition. |
| `02_trigger_support_pkg.sql` | Creates the trigger support package containing shared error handling and maintenance-mode functionality. |
| `03_row_level_triggers.sql` | Creates the row-level validation and protection triggers. |
| `04_audit_cascade_triggers.sql` | Creates the audit, status cascade, capacity and maintenance triggers. |
| `05_report_pkg_audit.sql` | Extends the existing reporting package with the audit report procedure. |
| `06_go_live_test.sql` | Executes the Go-Live tests for the implemented trigger rules. |
| `07_trigger_management.sql` | Tests trigger inventory, disabling, enabling, validity and final database baseline conditions. |

The scripts are intended to be executed in numerical order because later phases depend on database objects created in earlier phases.

## 4. Phase 0: Setup and Baseline Results

Before implementing the triggers, the initial setup and baseline script was executed to examine the existing Registrar database.

The baseline checks focused on three areas:

1. Grade mismatches between enrollment scores and recorded grades.
2. Course capacity violations.
3. Student information formatting problems.

### 4.1 Initial baseline results

| Baseline check | Initial result |
|---|---:|
| Grade mismatches | 13 |
| Course capacity violations | 0 |
| Student formatting issues | 0 |

The database initially contained 13 grade mismatches. No course capacity violations or student formatting problems were detected.

### 4.2 Importance of the baseline

Establishing the baseline was important because it provided a reference point for evaluating the effects of the triggers. Without checking the database before implementation, it would have been difficult to distinguish existing data problems from problems introduced during testing.

The same checks were repeated after the Go-Live tests and rollback. This allowed the original database condition to be compared with the final condition.

## 5. Phase 1: Trigger Support Package

**Package name:** `TRG_SUPPORT_PKG`

The trigger support package was created to centralize application error handling and maintenance-mode functionality. Instead of defining separate error-handling logic in every trigger, the triggers can call the shared routines in this package.

### 5.1 Application error constants

The package defines nine application error constants.

| Constant | Error code | Purpose |
|---|---:|---|
| `C_ERR_INVALID_STUDENT` | -20101 | Invalid student information |
| `C_ERR_STUDENT_NOT_ACTIVE` | -20102 | Student is not active |
| `C_ERR_COURSE_FULL` | -20103 | Course capacity has been exceeded |
| `C_ERR_INVALID_SCORE` | -20104 | Invalid score |
| `C_ERR_GRADE_CHANGE` | -20105 | Invalid grade change |
| `C_ERR_COURSE_IN_USE` | -20106 | Course cannot be deleted because it is in use |
| `C_ERR_CAPACITY_TOO_LOW` | -20107 | Course capacity cannot be reduced below the active enrollment count |
| `C_ERR_MAINTENANCE_MODE` | -20108 | Enrollment modifications are blocked during maintenance |
| `C_ERR_GPA_TOO_LOW` | -20109 | Student GPA does not meet the enrollment requirement |

### 5.2 Public routines

The package exposes the following public routines:

- `RAISE_ERROR(p_code, p_detail)` raises a consistent application error using the supplied error code and optional detail.
- `SET_MAINTENANCE_MODE(p_on)` activates or deactivates maintenance mode.
- `IS_MAINTENANCE_MODE` returns the current maintenance-mode state.

The package also contains a private Boolean variable named `G_MAINTENANCE_MODE`, which is initially set to `FALSE`.

### 5.3 Compilation and verification

The package specification and package body compiled successfully and were verified as VALID.

### 5.4 Design explanation

Using a shared support package makes error handling easier to maintain because the application error codes and maintenance-mode operations are defined in one place. It also helps ensure that different triggers return consistent errors when the same business rule is violated.

The maintenance-mode variable allows the enrollment triggers to check whether modifications should be temporarily blocked without duplicating the maintenance-mode logic in multiple triggers.

## 6. Phase 2: Row-Level Validation Triggers

Four row-level triggers were implemented to validate and protect individual database records.

### 6.1 Row-level trigger inventory

| Trigger | Timing | Events | Rule |
|---|---|---|---|
| `TRG_STUDENTS_VALIDATE` | BEFORE EACH ROW | INSERT, UPDATE | R1 |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | BEFORE EACH ROW | INSERT | R2, R3, R11 |
| `TRG_ENROLLMENTS_SCORE` | BEFORE EACH ROW | INSERT, UPDATE OF SCORE, GRADE | R5, R6 |
| `TRG_COURSES_PROTECT` | BEFORE EACH ROW | DELETE, UPDATE OF MAX_STUDENTS | R9 |

### 6.2 Student validation trigger

`TRG_STUDENTS_VALIDATE` executes before a student record is inserted or updated.

It validates student information and applies the required formatting and validation rules before the database accepts the row.

### 6.3 Enrollment validation trigger

`TRG_ENROLLMENTS_BEFORE_INSERT` executes before a new enrollment is inserted.

It handles enrollment defaults and checks the applicable student status and GPA restrictions. It ensures that an enrollment cannot be inserted when the relevant student eligibility requirements are not satisfied.

### 6.4 Score and grade validation trigger

`TRG_ENROLLMENTS_SCORE` executes before an enrollment is inserted or when its score or grade is updated.

It validates score information and protects the relationship between the recorded score and grade. It prevents invalid scores and unauthorized grade changes.

### 6.5 Course protection trigger

`TRG_COURSES_PROTECT` executes before a course is deleted or its maximum student capacity is updated.

It protects courses from prohibited deletion when they are in use and prevents the course capacity from being reduced below the permitted active enrollment count.

### 6.6 Row-level validation results

All four triggers compiled successfully and were verified as VALID and ENABLED.

### 6.7 Row-level versus statement-level triggers

A row-level trigger executes separately for each row affected by a DML statement. For example, `TRG_STUDENTS_VALIDATE` executes for each student record being inserted or updated.

A statement-level trigger executes once for the entire SQL statement, regardless of how many rows the statement affects. This difference is important when a business rule needs to examine the overall result of a statement rather than validate only one individual row.

## 7. Phase 3: Audit, Cascade and Statement-Level Triggers

Four additional triggers were implemented to provide audit logging, automatic enrollment status changes, course capacity enforcement and maintenance protection.

### 7.1 Trigger inventory

| Trigger | Timing | Level | Events | Rule |
|---|---|---|---|---|
| `TRG_ENROLLMENTS_AUDIT` | AFTER | ROW | INSERT, UPDATE, DELETE | R7 |
| `TRG_STUDENTS_STATUS_CASCADE` | AFTER | ROW | UPDATE OF STATUS | R8 |
| `TRG_ENROLLMENTS_CAPACITY` | AFTER | STATEMENT | INSERT, UPDATE OF STATUS | R4 |
| `TRG_ENROLLMENTS_MAINTENANCE` | BEFORE | STATEMENT | INSERT, UPDATE, DELETE | R10 |

### 7.2 Enrollment audit trigger

`TRG_ENROLLMENTS_AUDIT` records changes made to enrollment records in the `ENROLLMENT_AUDIT` table.

The trigger uses Oracle's conditional predicates to identify the type of DML operation:

- `INSERTING` identifies an INSERT operation.
- `UPDATING` identifies an UPDATE operation.
- `DELETING` identifies a DELETE operation.

The audit information includes the enrollment ID, student ID, course ID, action performed, old and new values where applicable, database user and date and time of the change.

The action is stored using the following values:

| Action | Meaning |
|---|---|
| I | INSERT |
| U | UPDATE |
| D | DELETE |

This allows changes to enrollment records to be tracked even when the original enrollment record is later modified or deleted.

### 7.3 Student status cascade trigger

`TRG_STUDENTS_STATUS_CASCADE` executes after a student's status changes from `Active` to another status.

When this happens, the trigger automatically updates that student's active enrollments to `Dropped`.

This maintains consistency between the student's current status and the status of their enrollments. It prevents enrollments from remaining active when the student is no longer active.

### 7.4 Statement-level capacity trigger

`TRG_ENROLLMENTS_CAPACITY` executes after an INSERT or an UPDATE of enrollment status has completed.

It checks the number of active enrollments for each course by grouping enrollment records by course and comparing the active enrollment count with the course's maximum capacity.

If the active enrollment count exceeds the permitted capacity, the trigger raises the course-full application error through `TRG_SUPPORT_PKG`.

The capacity check was implemented at statement level to avoid the mutating-table problem that can occur when a row-level trigger queries the same table being modified.

### 7.5 Maintenance-mode trigger

`TRG_ENROLLMENTS_MAINTENANCE` executes before INSERT, UPDATE or DELETE statements on the `ENROLLMENTS` table.

It checks the maintenance-mode state through `TRG_SUPPORT_PKG`. If maintenance mode is active, the trigger prevents the enrollment modification and raises application error `-20108`.

The trigger is statement-level because maintenance mode applies to the entire DML statement rather than to an individual enrollment row.

### 7.6 Compilation and testing results

All four triggers compiled successfully and were verified as VALID and ENABLED.

The following behaviours were tested:

- Recording enrollment INSERT, UPDATE and DELETE operations in the audit table.
- Automatically dropping active enrollments when a student's status changes.
- Preventing course capacity from being exceeded.
- Blocking enrollment modifications while maintenance mode is active.

The tests confirmed that the triggers performed their intended responsibilities.

## 8. Phase 4: Audit Report

The existing `REPORT_PKG` was extended with a new public procedure named `AUDIT_REPORT`.

### 8.1 Procedure signature

```sql
PROCEDURE audit_report(
    p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
);
```

The procedure accepts a timestamp parameter that determines the starting point for retrieving audit records.

### 8.2 Cursor implementation

The procedure uses an explicit outer cursor to retrieve distinct enrollments that have audit records from the specified timestamp.

A parameterized inner cursor retrieves the audit history for each enrollment using the enrollment ID.

The inner cursor is processed using a cursor FOR loop. This allows the procedure to display the audit records associated with each enrollment without manually opening and closing the inner cursor.

### 8.3 Report information

The report displays:

- Student name.
- Course code.
- Enrollment audit action.
- Relevant audit changes.
- INSERT total.
- UPDATE total.
- DELETE total.

The totals are calculated using counters inside the processing loop.

### 8.4 Controlled audit report test

A controlled transaction was used to generate three audit operations for one enrollment:

1. An INSERT operation.
2. An UPDATE operation that changed the score to 92.5 and resulted in grade A.
3. A DELETE operation.

The report displayed the three operations and calculated the following totals:

| Audit operation | Actual count |
|---|---:|
| INSERT | 1 |
| UPDATE | 1 |
| DELETE | 1 |

The test used student 1001, Alice Johnson, and course 104, CS301. The temporary enrollment was deleted after the audit report was verified, and the test transaction was rolled back.

### 8.5 Compilation result

The `REPORT_PKG` package specification and package body were verified as VALID.

The audit report demonstrated how the audit table and reporting package can be used together to retrieve the history of enrollment changes.

## 9. Phase 5: Go-Live Testing and Trigger Management

### 9.1 Go-Live testing

**Script:** `06_go_live_test.sql`

The Go-Live script tested the implemented trigger rules using normal DML statements and individual PL/SQL test blocks.

Each test checked whether the expected operation succeeded or whether the correct application error was raised.

### 9.2 Go-Live test results

| Test | Description | Actual result |
|---|---|---|
| G1 | Correct existing grade mismatches | 71 rows updated; grade mismatches reduced to 0 |
| G2 | Insert a student with irregular name and email formatting | Name and email normalized; default status Active |
| G3 | Insert a student with an invalid email | Error -20101 |
| G4 | Set student 1001 to an invalid status | Error -20101 |
| G5 | Insert an enrollment without specifying date and status | Date and Active status assigned; enrollment ID 218 |
| G6 | Enroll student 1016 in course 110 despite insufficient GPA | Error -20109 |
| G7 | Suspend student 1049 | One active enrollment changed to Dropped |
| G8 | Enroll suspended student 1049 in course 105 | Error -20102 |
| G9 | Set course 115 capacity to 3 | Operation accepted |
| G10 | Enroll student 1020 in full course 115 | Error -20103 |
| G11 | Reduce course 115 capacity below its active enrollment count | Error -20107 |
| G12 | Update enrollment 218 score to 87.3 | Stored score 87.5 and grade B |
| G13 | Assign score 105 to enrollment 5 | Error -20104 |
| G14 | Change enrollment 5 grade directly to A | Error -20105 |
| G15 | Delete course 101 while it is in use | Error -20106 |
| G16 | Delete enrollment 75 while maintenance mode is active | Error -20108 |
| G17 | Generate and display enrollment audit information | INSERT 1, UPDATE 73, DELETE 0 |
| G18 | Roll back the Go-Live transaction | Original baseline restored |

### 9.3 Explanation of important test results

**G1 – Grade correction**

The test updated 71 enrollment rows. The grade mismatch check returned zero after the update, demonstrating that the existing mismatches could be corrected using the implemented score and grade validation logic.

**G2 – Student formatting**

A student was inserted using irregular capitalization and extra spaces in the name and email fields. The trigger normalized the values and applied the default `Active` status.

**G5 – Enrollment defaults**

A new enrollment was inserted without specifying an enrollment date or status. The trigger applied the required defaults. The generated enrollment ID was 218.

**G7 – Student status cascade**

Student 1049 was changed to `Suspended`. The cascade trigger automatically changed one active enrollment to `Dropped`.

**G9 and G10 – Course capacity**

The capacity of course 115 was set to 3 and accepted. An additional enrollment that would exceed the capacity was rejected with application error `-20103`.

**G12 – Score normalization**

Enrollment 218 was updated with a score of 87.3. The stored score was normalized to 87.5 and the resulting grade was B.

**G16 – Maintenance mode**

The maintenance-mode test activated maintenance mode and attempted to delete enrollment 75. The operation was blocked with error `-20108`.

**G17 – Audit results**

The audit report displayed the changes produced during the Go-Live tests. The final audit totals were one INSERT, 73 UPDATE operations and zero DELETE operations.

### 9.4 Rollback verification

After the Go-Live tests, the transaction was rolled back to ensure that temporary test data and changes were not permanently stored.

The final verification returned:

| Verification item | Actual result after rollback |
|---|---:|
| Students | 50 |
| Enrollments | 75 |
| Course 115 capacity | 35 |
| Audit rows | 0 |
| Grade mismatches | 13 |

The 13 grade mismatches were the same mismatches identified during Phase 0. Their return after rollback was expected because the Go-Live changes were part of the temporary test transaction.

The original student and enrollment counts were also restored, course 115 returned to its original capacity of 35, and the audit table contained zero rows.

This confirmed that the Go-Live test changes had been rolled back successfully.

### 9.5 Trigger management

**Script:** `07_trigger_management.sql`

The trigger management phase was used to verify that triggers could be inspected, disabled, tested, re-enabled and checked for validity.

The phase began by querying `USER_TRIGGERS` to display the trigger inventory and their current statuses.

A total of 10 triggers were identified in the schema.

### 9.6 Disabling the audit trigger

The audit trigger was temporarily disabled using:

```sql
ALTER TRIGGER trg_enrollments_audit DISABLE;
```

Its status was checked through `USER_TRIGGERS`, which returned `DISABLED`.

An enrollment update was then executed:

```sql
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;
```

The update succeeded, but the audit row count remained zero. This demonstrated that the disabled audit trigger did not record the enrollment update.

The test transaction was rolled back after verification.

### 9.7 Re-enabling the audit trigger

The audit trigger was re-enabled using:

```sql
ALTER TRIGGER trg_enrollments_audit ENABLE;
```

Its status was checked again through `USER_TRIGGERS`, and the result was `ENABLED`.

### 9.8 Final trigger and package validation

The final validation checked the trigger statuses through `USER_TRIGGERS` and the validity of database objects through `USER_OBJECTS`.

The 10 triggers identified were:

1. `TRG_COURSES_PROTECT`
2. `TRG_SET_HIRE_DATE`
3. `TRG_UPDATE_SALARY`
4. `TRG_ENROLLMENTS_AUDIT`
5. `TRG_ENROLLMENTS_BEFORE_INSERT`
6. `TRG_ENROLLMENTS_CAPACITY`
7. `TRG_ENROLLMENTS_MAINTENANCE`
8. `TRG_ENROLLMENTS_SCORE`
9. `TRG_STUDENTS_STATUS_CASCADE`
10. `TRG_STUDENTS_VALIDATE`

All 10 triggers were ENABLED, and their database objects were VALID.

The following packages and package bodies were also verified as VALID:

- `TRG_SUPPORT_PKG`
- `TRG_SUPPORT_PKG` body
- `REPORT_PKG`
- `REPORT_PKG` body

Packages do not have an ENABLED status like triggers; their compilation validity was checked separately.

### 9.9 Final baseline verification

The three Phase 0 baseline checks were executed again.

| Baseline check | Initial result | Final result |
|---|---:|---:|
| Grade mismatches | 13 | 13 |
| Course capacity violations | 0 | 0 |
| Student formatting issues | 0 | 0 |

The final results matched the original baseline. This confirmed that the temporary Go-Live test changes had not permanently modified the original database data.

## 10. README Questions

### 10.1 Question 1: Mutating Table Problem

During the implementation of the course capacity rule, a temporary row-level capacity-check approach was tested. This approach attempted to query the `ENROLLMENTS` table from a row-level trigger attached to the same table.

Oracle returned the error:

`ORA-04091: table is mutating, trigger/function may not see it`

A mutating-table error occurs when a row-level trigger attempts to query or modify the table that is currently being changed by the triggering DML statement. Oracle restricts this operation because the table may be in an intermediate state while individual rows are being processed.

In this assignment, the capacity rule required checking the total number of active enrollments for a course. Performing this query inside a row-level trigger on `ENROLLMENTS` caused the mutating-table problem.

The temporary row-level approach was therefore replaced with the statement-level trigger `TRG_ENROLLMENTS_CAPACITY`.

The final trigger executes after the INSERT or relevant UPDATE statement has completed. At that stage, it can examine the affected enrollment data and compare the active enrollment count with the course capacity without querying the mutating table from a row-level trigger.

The corrected implementation successfully enforced the capacity rule and passed the Go-Live capacity tests.

### 10.2 Question 2: ALTER TRIGGER and Implicit Commits

`ALTER TRIGGER` is a Data Definition Language (DDL) statement in Oracle. DDL statements have transaction implications because Oracle performs implicit commits around DDL operations.

Before executing DDL, Oracle commits any pending transaction changes. After a successful DDL statement, Oracle also commits the DDL operation.

This means that executing `ALTER TRIGGER` while a transaction contains uncommitted DML changes can commit those changes unexpectedly. A developer who expects to roll back the DML afterward may discover that the changes have already been committed.

For this reason, trigger management was performed separately from the Go-Live testing transaction.

The audit trigger was disabled, tested, and re-enabled during the trigger management phase rather than being disabled in the middle of the Go-Live transaction. This kept the DDL operations separate from the transaction used for the Go-Live tests and their rollback verification.

### 10.3 Question 3: Redundant Validation in registrar_pkg

Some validation rules may exist both in `REGISTRAR_PKG` and in database triggers. Although this may appear repetitive, the two layers provide different forms of protection.

The relevant rules include:

- **R3 – Student active-status validation:** Ensures that enrollment is only allowed for a student whose status satisfies the active-student requirement.
- **R4 – Course capacity validation:** Ensures that the number of active enrollments does not exceed the maximum capacity of the course.
- **R11 – GPA requirement:** Ensures that students satisfy the required GPA condition for the relevant courses.

The package-level checks provide early validation when a caller uses the Registrar package. This allows the package to reject an invalid request before attempting to complete the operation.

The database triggers provide an additional layer of protection because database changes can also be performed through other SQL statements or application processes that do not call `REGISTRAR_PKG`.

If the validation existed only in the package, a user could potentially bypass the package by executing direct DML statements against the tables. The triggers help ensure that the business rules are still enforced at the database level.

Keeping both forms of validation therefore provides defense in depth. The package supports controlled application operations, while the triggers protect the underlying database records.

## 11. Trigger Execution Order for an INSERT on ENROLLMENTS

When an INSERT statement is executed against the `ENROLLMENTS` table, Oracle processes the relevant statement-level and row-level triggers according to their timing.

The relevant stages in this implementation are:

### 11.1 BEFORE STATEMENT

`TRG_ENROLLMENTS_MAINTENANCE` executes before the INSERT statement begins processing individual rows.

It checks whether maintenance mode is active. If maintenance mode is enabled, the trigger raises application error `-20108` and prevents the operation.

### 11.2 BEFORE EACH ROW

`TRG_ENROLLMENTS_BEFORE_INSERT` executes for each row being inserted.

It validates the enrollment details, applies the required defaults and checks the relevant student status and GPA requirements.

`TRG_ENROLLMENTS_SCORE` also executes before each inserted row because it handles INSERT events as well as updates of score and grade.

It validates the score and grade information for the new enrollment.

Both triggers are BEFORE EACH ROW triggers. Their relative order should not be assumed unless an explicit ordering relationship is defined.

### 11.3 AFTER EACH ROW

`TRG_ENROLLMENTS_AUDIT` executes after each enrollment row has been inserted.

It records the new enrollment information in `ENROLLMENT_AUDIT` and identifies the action as `I`.

### 11.4 AFTER STATEMENT

`TRG_ENROLLMENTS_CAPACITY` executes after the entire INSERT statement has completed.

It checks the active enrollment count against the maximum course capacity. If the operation has caused a capacity violation, the trigger raises application error `-20103`.

### 11.5 Summary of the INSERT processing stages

| Stage | Trigger | Responsibility |
|---|---|---|
| BEFORE STATEMENT | `TRG_ENROLLMENTS_MAINTENANCE` | Checks maintenance mode |
| BEFORE EACH ROW | `TRG_ENROLLMENTS_BEFORE_INSERT` | Validates enrollment information and eligibility |
| BEFORE EACH ROW | `TRG_ENROLLMENTS_SCORE` | Validates score and grade |
| AFTER EACH ROW | `TRG_ENROLLMENTS_AUDIT` | Records the INSERT in the audit table |
| AFTER STATEMENT | `TRG_ENROLLMENTS_CAPACITY` | Checks course capacity |

The statement-level triggers execute once for the entire DML statement, while the row-level triggers execute for each affected row.

The capacity check is performed after the statement because it needs to evaluate the resulting active enrollment count. This also avoids the mutating-table problem associated with querying `ENROLLMENTS` from a row-level trigger on the same table.

## 12. Design Decisions

Several design decisions were applied during the implementation to ensure that the triggers were organized, reusable and consistent.

### 12.1 Shared trigger support package

`TRG_SUPPORT_PKG` was used to centralize application error codes, error handling and maintenance-mode functionality. This avoided repeating the same error-handling logic in multiple triggers.

### 12.2 Use of BEFORE row-level triggers

BEFORE row-level triggers were used for validation that needs to take place before individual records are accepted. Examples include student validation, enrollment eligibility, score validation and course protection.

This allows invalid data to be rejected before it is stored.

### 12.3 Use of an AFTER row-level audit trigger

The audit trigger was implemented as an AFTER row-level trigger because the assignment requires recording changes made to individual enrollment records.

It uses the old and new row values where applicable to preserve information about what changed.

### 12.4 Automatic enrollment status cascade

The student status cascade trigger was implemented to maintain consistency between student status and enrollment status.

When a student's status changes from Active to another status, their active enrollments are automatically changed to Dropped.

### 12.5 Statement-level course capacity validation

The capacity rule was implemented as an AFTER STATEMENT trigger rather than a row-level trigger.

This decision was made after the temporary row-level implementation produced the mutating-table error. The statement-level trigger checks the final result of the DML statement and avoids querying the mutating table during row processing.

### 12.6 Statement-level maintenance protection

Maintenance protection was implemented as a BEFORE STATEMENT trigger because maintenance mode applies to the entire enrollment DML operation.

This prevents the statement from proceeding when maintenance mode is active.

### 12.7 Extending the existing reporting package

The audit report procedure was added to the existing `REPORT_PKG` instead of creating an unrelated reporting package.

This keeps the audit reporting functionality within the existing reporting structure and uses cursors to display enrollment audit history.

### 12.8 Separate testing and trigger management

The Go-Live tests and trigger management operations were kept in separate scripts.

This was important because trigger management uses DDL statements such as `ALTER TRIGGER`, which have implicit commit behaviour. Keeping the management operations separate helped protect the Go-Live transaction and its rollback verification.

## 13. Challenges and Lessons Learned

During the assignment, several important database development concepts were applied and tested.

### 13.1 Mutating-table error

One of the main challenges was implementing the course capacity rule. The initial row-level approach produced ORA-04091 because it attempted to query the `ENROLLMENTS` table while the same table was being modified.

This was resolved by moving the capacity check into the statement-level `TRG_ENROLLMENTS_CAPACITY` trigger. This demonstrated why trigger timing and trigger level must be considered when designing database rules.

### 13.2 Trigger validation and application errors

Another important part of the assignment was verifying that invalid operations returned the correct application error codes.

The support package made it possible to use consistent error codes across the triggers. The Go-Live tests checked these errors to confirm that the database rejected invalid student information, enrollment requests, scores, grades and course changes.

### 13.3 Audit logging

The audit implementation demonstrated how database triggers can automatically record changes without requiring every application process to insert audit records manually.

The controlled audit test generated INSERT, UPDATE and DELETE operations and confirmed that the report could display the corresponding history.

### 13.4 Transaction management

The Go-Live tests demonstrated the importance of using transactions carefully. Temporary changes were tested and then rolled back so that the original student, enrollment, course and audit data could be restored.

The final baseline checks confirmed that the original database condition was preserved.

### 13.5 DDL and trigger management

The trigger management phase demonstrated that disabling and enabling triggers requires special care because `ALTER TRIGGER` is a DDL operation with implicit commit behaviour.

The audit trigger was tested separately from the Go-Live transaction, then re-enabled and verified.

### 13.6 Object validity and final verification

The final validation demonstrated the importance of checking both trigger status and database object validity.

A trigger should not only exist; it should also be enabled and valid before the database is considered ready. The package specifications and bodies were also checked for valid compilation status.

### 13.7 Overall lessons learned

This assignment demonstrated that database triggers are useful for enforcing business rules automatically and protecting data consistency across different database operations.

It also showed that choosing the correct trigger timing and level is essential. Row-level triggers are appropriate for individual record validation and auditing, while statement-level triggers are useful when a rule needs to evaluate the overall result of a DML statement.

The implementation also reinforced the importance of reusable PL/SQL packages, audit logging, transaction control, error handling and systematic testing.

---

## 14. Final Project Status

The assignment implementation covered all five phases:

| Phase | Work completed | Result |
|---|---|---|
| Phase 0 | Setup and baseline verification | Completed |
| Phase 1 | Trigger support package | Completed |
| Phase 2 | Row-level validation triggers | Completed |
| Phase 3 | Audit, cascade and statement-level triggers | Completed |
| Phase 4 | Audit report procedure | Completed |
| Phase 5.1 | Go-Live testing | Completed |
| Phase 5.2 | Trigger management and final validation | Completed |

The final database verification confirmed that:

- All 10 identified triggers were ENABLED.
- All 10 trigger objects were VALID.
- `TRG_SUPPORT_PKG` specification and body were VALID.
- `REPORT_PKG` specification and body were VALID.
- The original student and enrollment counts were restored after rollback.
- Course 115 returned to its original capacity of 35.
- The audit table contained zero rows after rollback.
- The original baseline of 13 grade mismatches, zero capacity violations and zero student formatting issues was restored.

**The Assignment 6 implementation and testing phases were completed, with the original database baseline preserved after the Go-Live transaction was rolled back.**

---

**End of Assignment 6 README**
