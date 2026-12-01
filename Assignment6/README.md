# Assignment 6 
Database Triggers and Trigger Management

** Name:** Nelia Pius Okumu  
** ID:** 28215  


## 1. Purpose

Assignment 6 moves important Registrar rules from the application level into the database using Oracle triggers.

In Assignment 4, I built the Registrar Module using procedures and functions, and in Assignment 5 I reorganised the module into packages. In this assignment, I used triggers so that important rules are enforced even when someone bypasses the Registrar package and changes the database tables directly using SQL Developer.

The assignment covers BEFORE and AFTER triggers, row-level and statement-level triggers, `:NEW` and `:OLD`, the `WHEN` clause, `INSERTING`, `UPDATING` and `DELETING` predicates, `RAISE_APPLICATION_ERROR`, audit trails, cascading changes, the mutating-table problem and trigger management.

The project also reuses the Assignment 5 packages, especially `REG_UTIL_PKG` and `REPORT_PKG`, and adds the new package `TRG_SUPPORT_PKG`.

# 2. Project Files

The Assignment6 folder contains the following scripts:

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
└── README.md
```

The scripts are designed to be executed in numerical order.

### Script 01 – Setup and Baseline

Creates:

- `ENROLLMENT_AUDIT`
- `ENROLLMENT_AUDIT_SEQ`

It also runs the three Phase 0 baseline queries for:

1. Grade mismatches
2. Course capacity violations
3. Student formatting problems

### Script 02 – Trigger Support Package

Creates `TRG_SUPPORT_PKG`.

The package provides:

- Standard error constants
- `RAISE_ERROR`
- Maintenance mode procedures/functions
- A private maintenance-mode variable

### Script 03 – Validation Triggers

Creates the BEFORE row-level validation triggers:

- `TRG_STUDENTS_VALIDATE`
- `TRG_ENROLLMENTS_BEFORE_INSERT`
- `TRG_ENROLLMENTS_SCORE`
- `TRG_COURSES_PROTECT`

### Script 04 – Audit, Cascade and Statement-Level Triggers

Creates:

- `TRG_ENROLLMENTS_AUDIT`
- `TRG_STUDENTS_STATUS_CASCADE`
- `TRG_ENROLLMENTS_CAPACITY`
- `TRG_ENROLLMENTS_MAINTENANCE`

It also contains the mutating-table experiment used to demonstrate why the capacity check must be statement-level.

### Script 05 – Audit Report

Recreates `REPORT_PKG` and adds:

```text
AUDIT_REPORT
```

The procedure reports changes stored in `ENROLLMENT_AUDIT`.

### Script 06 – Go-Live Test

Runs the direct SQL tests G1–G18 to prove that the triggers enforce the rules even when the Registrar package is bypassed.

### Script 07 – Trigger Management

Provides the DBA management checks required in Section 5.2.

# 3. Phase 0 – Setup and SQL Baseline

The first phase created the audit table and sequence.

The audit table contains:

- `AUDIT_ID`
- `ENROLLMENT_ID`
- `STUDENT_ID`
- `COURSE_ID`
- `ACTION`
- Old and new status
- Old and new score
- Old and new grade
- `CHANGED_BY`
- `CHANGED_AT`

The `ACTION` column accepts only:

```text
I = INSERT
U = UPDATE
D = DELETE
```

## Baseline Results

Before the trigger implementation, the database contained some existing data-quality problems.

The baseline results were:

| Baseline check | Result |
|---|---:|
| Grade mismatches | 13 |
| Capacity violations | 0 |
| Student formatting issues | 0 |

The 13 grade mismatches represented older data where the stored letter grade did not match the grade calculated from the score.

The capacity query returned no rows. This was a valid result because no course had more Active enrollments than its maximum capacity.

The student formatting query also returned no rows.

# 4. Phase 1 – TRG_SUPPORT_PKG

`TRG_SUPPORT_PKG` was created to provide shared functionality for all the triggers.

The package contains the required error constants:

```text
c_err_invalid_student
c_err_student_not_active
c_err_course_full
c_err_invalid_score
c_err_grade_change
c_err_course_in_use
c_err_capacity_too_low
c_err_maintenance_mode
c_err_gpa_too_low
```

The corresponding error codes are:

```text
-20101
-20102
-20103
-20104
-20105
-20106
-20107
-20108
-20109
```

The package also provides:

```text
raise_error()
set_maintenance_mode()
is_maintenance_mode()
```

The maintenance flag is stored as a private package variable in the package body and is initially set to `FALSE`.

This means that triggers cannot directly modify the variable. They must use the package procedures.

The package was tested using two different error codes, and the SQL codes were compared with the corresponding constants.

The Assignment 5 utility functions were also tested:

```text
reg_util_pkg.letter_grade(95)
reg_util_pkg.round_score(87.3)
```

The results confirmed that the previous package functionality was still available.

# 5. Phase 2 – BEFORE Row-Level Validation Triggers

## 5.1 TRG_STUDENTS_VALIDATE – Rule R1

This trigger is a BEFORE row-level trigger on `STUDENTS`.

It:

- Trims first names
- Trims last names
- Applies `INITCAP`
- Converts e-mail addresses to lower case
- Supplies `Active` when status is missing
- Checks the e-mail format
- Checks that status is one of the allowed values

Invalid student data is rejected through:

```text
TRG_SUPPORT_PKG.RAISE_ERROR
```

using error `-20101`.

## 5.2 TRG_ENROLLMENTS_BEFORE_INSERT – Rules R2, R3 and R11

This trigger is a BEFORE row-level trigger on `ENROLLMENTS`.

For a new enrollment, it supplies:

```text
ENROLLMENT_DATE = SYSDATE
STATUS = Active
```

when these values are not provided.

It also checks the student's status.

Only students whose status is `Active` can be enrolled.

For 500-level courses, it checks the student's GPA. A GPA below 3.0 is rejected with error `-20109`.

## 5.3 TRG_ENROLLMENTS_SCORE – Rules R5 and R6

This BEFORE row-level trigger handles score and grade validation.

It uses the Oracle predicates:

```text
INSERTING
UPDATING('GRADE')
UPDATING('SCORE')
```

The trigger:

- Rejects scores outside 0–100
- Rounds valid scores to the nearest 0.5
- Calculates the letter grade automatically
- Allows the grade to become NULL when the score is NULL
- Prevents a grade from being changed by itself

The score and grade functions from `REG_UTIL_PKG` are reused instead of duplicating the grading logic.

## 5.4 TRG_COURSES_PROTECT – Rule R9

This BEFORE row-level trigger protects the `COURSES` table.

It uses:

```text
DELETING
UPDATING
```

When a course is deleted, the trigger checks whether the course has enrollments.

If it does, the deletion is rejected with:

```text
-20106
```

The trigger also prevents `MAX_STUDENTS` from being changed to a value below the current number of Active enrollments.

That situation is rejected with:

```text
-20107
```

# 6. Phase 3 – Audit, Cascade and Statement-Level Triggers

## 6.1 TRG_ENROLLMENTS_AUDIT – Rule R7

`TRG_ENROLLMENTS_AUDIT` is an AFTER row-level trigger on `ENROLLMENTS`.

It handles:

```text
INSERT
UPDATE
DELETE
```

The trigger uses the appropriate `:OLD` and `:NEW` values and stores the change in `ENROLLMENT_AUDIT`.

For an INSERT, the old values are NULL.

For a DELETE, the new values are NULL.

For an UPDATE, both old and new values are recorded.

The audit record also stores:

```text
USER
SYSTIMESTAMP
```

This provides a record of who made the change and when it occurred.

## 6.2 TRG_STUDENTS_STATUS_CASCADE – Rule R8

`TRG_STUDENTS_STATUS_CASCADE` is an AFTER row-level trigger on `STUDENTS`.

It uses a `WHEN` clause so that the body runs only when a student changes from:

```text
Active
```

to another status.

When this happens, all of that student's Active enrollments are changed to:

```text
Dropped
```

The trigger also prints the number of enrollments changed using:

```text
SQL%ROWCOUNT
```

The Go-Live test demonstrated this using student `1049`.

The result was:

```text
Cascade: 1 enrollment(s) set to Dropped for student 1049
```

## 6.3 TRG_ENROLLMENTS_CAPACITY – Rule R4

The capacity rule is implemented using an AFTER statement-level trigger.

The trigger checks Active enrollments using `GROUP BY` and `HAVING`.

If the number of Active enrollments becomes greater than the course capacity, the trigger raises the course-full error.

This design was necessary because a row-level trigger cannot query the same `ENROLLMENTS` table while that table is being modified.

# 7. Mutating-Table Problem

The assignment required an experiment to demonstrate the mutating-table problem.

A temporary row-level trigger was created that attempted to query `ENROLLMENTS` while an enrollment was being inserted.

Oracle returned:

```text
ORA-04091: table ... is mutating
```

This happened because the row-level trigger was trying to query a table that was currently being changed.

The temporary trigger was then removed.

The correct capacity trigger was enabled again.

The lesson from this experiment was that a row-level trigger should handle the current row, while a statement-level trigger should be used when the rule needs to inspect other rows of the same table.

Therefore, Rule R4 was implemented in:

```text
TRG_ENROLLMENTS_CAPACITY
```

as an AFTER statement-level trigger.

# 8. TRG_ENROLLMENTS_MAINTENANCE – Rule R10

`TRG_ENROLLMENTS_MAINTENANCE` is a BEFORE statement-level trigger.

It checks:

```text
TRG_SUPPORT_PKG.IS_MAINTENANCE_MODE
```

If maintenance mode is enabled, all INSERT, UPDATE and DELETE operations on `ENROLLMENTS` are rejected with:

```text
-20108
```

A statement-level trigger is appropriate because the rule applies to the whole DML statement rather than to the values of an individual row.


# 9. Order of Triggers During an ENROLLMENTS INSERT

For an INSERT into `ENROLLMENTS`, the trigger design works in the following general order:

### 1. BEFORE statement

`TRG_ENROLLMENTS_MAINTENANCE`

Checks whether maintenance mode is enabled.

### 2. BEFORE row

The row-level validation triggers process the new enrollment.

`TRG_ENROLLMENTS_BEFORE_INSERT`:

- Supplies the date
- Supplies the Active status
- Checks the student's status
- Checks the GPA requirement for 500-level courses

`TRG_ENROLLMENTS_SCORE`:

- Validates the score
- Rounds the score
- Calculates the grade

### 3. The INSERT occurs

The enrollment row is written to the table.

### 4. AFTER row

`TRG_ENROLLMENTS_AUDIT` records the INSERT in the audit table.

### 5. AFTER statement

`TRG_ENROLLMENTS_CAPACITY` checks the complete set of Active enrollments for capacity violations.

The important design decision is that rules depending only on the current row are handled by row-level triggers, while rules requiring a query of other rows are handled at statement level.

# 10. Phase 4 – Audit Report

`REPORT_PKG` was recreated with the required:

```text
AUDIT_REPORT
```

procedure.

The procedure reads the audit information and reports enrollment changes.

The report identifies:

- Enrollment
- Student
- Course
- Action
- Old values
- New values
- User
- Time

It also counts the number of:

```text
INSERTS
UPDATES
DELETES
```

The package was compiled successfully and verified as valid.

# 11. Phase 5 – Go-Live Test

The Go-Live test was designed to prove that the database rules work even when users bypass the Registrar package.

The tests use direct SQL statements.

The tests performed were:

| Test | Purpose | Actual result |
|---|---|---|
| G1 | Repair grade mismatches | 67 rows updated; mismatches became 0 |
| G2 | Valid student | Student 1051 inserted |
| G3 | Invalid e-mail | `ORA-20101` |
| G4 | Invalid status | `ORA-20101` |
| G5 | Score/grade test | Enrollment 76 became 87.5, grade B |
| G6 | 500-level GPA rule | `ORA-20109` |
| G7 | Student status cascade | 1 enrollment changed to Dropped |
| G8 | Inactive student enrollment | `ORA-20102` |
| G9 | Course capacity change | Course 115 changed to capacity 3 |
| G10 | Course full | `ORA-20103` |
| G11 | Capacity too low | `ORA-20107` |
| G12 | Score rounding | 87.3 became 87.5, grade B |
| G13 | Invalid score | `ORA-20104` |
| G14 | Grade-only change | `ORA-20105` |
| G15 | Course deletion protection | `ORA-20106` |
| G16 | Maintenance mode | `ORA-20108` |
| G17 | Audit report | INSERTS 0, UPDATES 73, DELETES 0 |
| G18 | Rollback | Rollback completed |

The actual database used for the assignment contained 71 enrollments, so some row counts differed from the example values in the assignment handout.

For example, G1 updated 67 scored enrollments rather than the 71 shown in the expected-result example.

The report records the actual results produced by the submitted database rather than changing the results to match the example.

# 12. Rollback and Final State

The Go-Live tests were executed after:

```text
SAVEPOINT GO_LIVE_START;
```

At the end of the tests:

```text
ROLLBACK TO GO_LIVE_START;
```

was used.

The final verification showed:

```text
Students: 50
Enrollments: 71
Course 115 capacity: 35
```

The Phase 0 verification after the tests showed:

```text
Grade mismatches: 0
Capacity violations: 0
Student formatting issues: 0
```

# 13. Phase 5.2 – Trigger Management

The `07_trigger_management.sql` script is intended for the database administrator after the Go-Live test.

It first lists the triggers from:

```text
USER_TRIGGERS
```

and displays:

- Trigger name
- Table
- Trigger type
- Triggering event
- Status

The script then disables:

```text
TRG_ENROLLMENTS_AUDIT
```

and runs:

```sql
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;
```

A SQL query checks the audit table and confirms that no audit row is written while the audit trigger is disabled.

The test update is then rolled back.

After that:

```text
TRG_ENROLLMENTS_AUDIT
```

is enabled again.

The script finally checks the validity and enabled status of the triggers and checks the validity of `REPORT_PKG`.

The three Phase 0 baseline queries are also executed again.

The final management checks returned:

```text
Grade mismatches: 0
Capacity violations: 0
Student formatting issues: 0
```

# 14. README Question 1 – Why Does the Capacity Check Use a Statement-Level Trigger?

The first attempt to perform the capacity check inside a row-level trigger caused the mutating-table error.

The row-level trigger was trying to query `ENROLLMENTS` while the same table was being changed. Oracle does not allow this because the table is in the middle of the DML operation.

The result was the Oracle mutating-table error:

```text
ORA-04091
```

The solution was to move the capacity check to an AFTER statement-level trigger.

The statement-level trigger waits until the DML statement has finished before checking the complete set of rows. Therefore, it can safely query `ENROLLMENTS`.

This is why Rule R4 is implemented using:

```text
TRG_ENROLLMENTS_CAPACITY
```

as a statement-level trigger.

# 15. README Question 2 – Why Is ALTER TRIGGER Kept Out of the Go-Live Transaction?

`ALTER TRIGGER` is a DDL statement.

DDL statements have transaction effects in Oracle because Oracle performs implicit commits around DDL.

This means that trigger management should not be mixed with the Go-Live transaction that is supposed to be controlled by a savepoint and rollback.

If trigger management were placed inside the Go-Live transaction, the DDL could interfere with the transaction and prevent the rollback from behaving as intended.

For this reason, the Go-Live tests are kept in:

```text
06_go_live_test.sql
```

while trigger management is kept separately in:

```text
07_trigger_management.sql
```

This keeps testing and administrative trigger management separate.

# 16. README Question 3 – Which Assignment 5 Checks Are Now Redundant?

The database triggers now enforce several rules that were previously checked inside the Assignment 5 `REGISTRAR_PKG`.

The main overlapping rules are:

- R3 – only Active students may be enrolled
- R4 – course capacity
- R11 – GPA requirement for 500-level courses

Because the triggers enforce these rules directly in the database, the corresponding package checks are no longer the final protection against invalid data.

However, I would keep the checks inside `REGISTRAR_PKG`.

The reason is that the package provides application-level validation and can give the user an early and clear response before the SQL statement reaches the database.

The triggers provide the final database-level protection if someone bypasses the package and changes the tables directly.

Therefore, keeping both levels gives:

```text
Application-level validation
+
Database-level protection
```

This provides stronger overall data integrity.

# 17. Design Decisions

Several design decisions were made during the implementation.

### Shared error handling

All trigger errors are sent through `TRG_SUPPORT_PKG.RAISE_ERROR`.

This avoids repeating the error-handling logic inside every trigger.

### Reusing Assignment 5 utilities

The existing:

```text
REG_UTIL_PKG.LETTER_GRADE
REG_UTIL_PKG.ROUND_SCORE
```

functions were reused instead of creating duplicate grading logic.

### Short triggers

The triggers focus on database events and delegate shared functionality to packages where appropriate.

### Row-level versus statement-level

Row-level triggers were used when the rule depends on the current row.

Statement-level triggers were used when the rule needs to inspect other rows in the same table.

### Audit trail

The audit trigger records database changes automatically instead of depending on application procedures.

### Maintenance mode

Maintenance mode is controlled through a private package variable so that it cannot be changed directly from outside the package.

# 18. Lessons Learned

The main lesson from this assignment was that triggers provide database-level protection that cannot be bypassed simply by avoiding the application procedures.

I learned that the timing and level of a trigger are very important.

BEFORE row-level triggers are useful for validating and changing `:NEW` values before they are stored.

AFTER row-level triggers are useful for recording changes and performing actions after a row has been changed.

Statement-level triggers are important when a rule needs to look at other rows of the same table.

The mutating-table experiment was especially useful because it demonstrated why a rule such as course capacity cannot safely be checked by querying the same table from a row-level trigger.

I also learned how audit triggers can automatically keep a history of database changes.

# 19. Challenges Faced

One of the main challenges was handling the mutating-table restriction.

Another challenge was coordinating several triggers that operate on the same tables while making sure that each trigger has a clear responsibility.

I also had to make sure that all trigger errors were routed through `TRG_SUPPORT_PKG` and that the existing Assignment 5 utility functions were reused.

The Go-Live testing also required care because several tests temporarily changed the database. Using a savepoint and rolling back at the end allowed the tests to be performed without permanently changing the original data.

Another challenge was that the actual database row counts were different from some of the example counts in the assignment handout. Therefore, I recorded the actual results produced by my database and explained the differences instead of changing the results.

# 20. Conclusion

Assignment 6 completed the database-level protection of the Registrar Module.

The project implemented triggers for student validation, enrollment defaults, student eligibility, score and grade validation, course protection, enrollment auditing, cascading status changes, course capacity, and maintenance mode.

The project also demonstrated the mutating-table problem and solved it using a statement-level trigger.

The Go-Live tests showed that the rules work when direct SQL statements are used instead of the Registrar package.

Finally, the trigger-management script provides the database administrator with a way to inspect, disable, test and re-enable the triggers and verify the final database state.

The final baseline checks returned zero grade mismatches, zero capacity violations and zero student formatting issues.
