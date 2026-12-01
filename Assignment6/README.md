# AUCA Registrar Module – Assignment 6
## Guarding the Registrar Data with Triggers

**Student:** Jarwin Worquie Monboe  
**Student ID:** 26233  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Branch:** `26233_jarwin_monboe_assignment6`

---

## 1. Project Overview

The purpose of this assignment was to protect the Registrar database rules using Oracle triggers. The triggers enforce the rules at database level, even when users make changes directly through SQL instead of using the `REGISTRAR_PKG`.

The work includes student validation, enrollment validation, score and grade handling, capacity checks, audit logging, status changes, course protection, and maintenance mode.

## 2. Project Files

| File | Purpose |
|---|---|
| `01_setup_and_baseline.sql` | Creates the audit table and sequence and checks the starting data. |
| `02_trg_support_pkg.sql` | Defines shared constants, error handling, and maintenance-mode controls. |
| `03_validation_triggers.sql` | Creates the student, enrollment, score, and course validation triggers. |
| `04_audit_cascade_triggers.sql` | Creates audit, status-cascade, capacity, and maintenance triggers. |
| `05_report_pkg_audit.sql` | Re-creates `REPORT_PKG` and adds the `audit_report` procedure. |
| `06_go_live_test.sql` | Runs the Go-Live tests and verifies rollback. |
| `07_trigger_management.sql` | Demonstrates trigger management and checks object status. |
| `README.md` | Explains the project, trigger design, test results, and assignment questions. |
| `26233_jarwin_monboe_assignment6.pdf` | Contains the assignment evidence, including the required screenshots and test outputs. |

## 3. Trigger Design

Eight triggers were created to enforce the required rules.

| Trigger | Timing | Main responsibility |
|---|---|---|
| `TRG_STUDENTS_VALIDATE` | BEFORE EACH ROW | Validates and formats student names, email, and status (R1). |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | BEFORE EACH ROW | Sets enrollment date and status, checks student status and 500-level GPA (R2, R3, R11). |
| `TRG_ENROLLMENTS_SCORE` | BEFORE EACH ROW | Validates scores, rounds them, and derives the letter grade (R5, R6). |
| `TRG_COURSES_PROTECT` | BEFORE EACH ROW | Prevents deleting courses with enrollments and lowering capacity below active enrollment count (R9). |
| `TRG_ENROLLMENTS_AUDIT` | AFTER EACH ROW | Records enrollment inserts, updates, and deletes (R7). |
| `TRG_STUDENTS_STATUS_CASCADE` | AFTER EACH ROW | Drops a student's active enrollments when the student stops being Active (R8). |
| `TRG_ENROLLMENTS_CAPACITY` | AFTER STATEMENT | Checks that active enrollments do not exceed course capacity (R4). |
| `TRG_ENROLLMENTS_MAINTENANCE` | BEFORE STATEMENT | Blocks enrollment changes when maintenance mode is enabled (R10). |

### 3.1 Supporting packages

`TRG_SUPPORT_PKG` centralizes error codes, error messages, and maintenance-mode controls. This avoids repeating error-handling logic in different triggers.

The triggers also use `REG_CONSTANTS_PKG` for shared status values. The score trigger reuses `REG_UTIL_PKG` functions for rounding scores and deriving letter grades.

The audit trigger uses `ENROLLMENT_AUDIT_SEQ` to generate audit IDs. The audit table stores the old and new values, action type, user, and timestamp.

### 3.2 INSERT firing order and trigger interaction

For an enrollment INSERT, the triggers run in this order:

1. `TRG_ENROLLMENTS_MAINTENANCE` – BEFORE STATEMENT.
2. `TRG_ENROLLMENTS_BEFORE_INSERT` – BEFORE EACH ROW.
3. `TRG_ENROLLMENTS_SCORE` – BEFORE EACH ROW, ordered after the enrollment validation trigger.
4. `TRG_ENROLLMENTS_AUDIT` – AFTER EACH ROW.
5. `TRG_ENROLLMENTS_CAPACITY` – AFTER STATEMENT.

This order checks the statement before processing rows, validates each row before it is saved, records the change, and checks capacity after the statement finishes.

When a student's status changes from Active to another status, `TRG_STUDENTS_STATUS_CASCADE` updates that student's Active enrollments to Dropped. Those enrollment updates cause the enrollment maintenance, audit, and capacity triggers to fire again. The enrollment insert trigger does not fire because the operation is an UPDATE, and the score trigger does not fire because the status update does not change the score or grade columns.

### 3.3 Design decisions

- **Shared support package:** Error codes and messages are kept in one package so that triggers use consistent error handling.
- **Statement-level capacity check:** The capacity trigger runs after the statement because querying `ENROLLMENTS` from a row-level trigger while that table is being changed can cause the mutating-table error.
- **R6 grade protection:** Any UPDATE statement that sets `grade` without setting `score` is rejected, even if the supplied grade is the same as the existing grade. The trigger checks the columns being updated, not only whether the grade value changed.
- **Maintenance mode:** The maintenance flag is a package variable, so it applies only to the database session that sets it. G16 works because enabling maintenance mode and attempting the delete happen in the same session. This does not provide a database-wide maintenance lock across all sessions.
- **Student email:** A NULL email is allowed. When an email is supplied, it is trimmed, converted to lowercase, and checked for a basic valid format.
- **Student status:** The trigger defaults a missing status to Active and accepts the allowed statuses: Active, Inactive, Suspended, and Graduated.
- **Status cascade:** The student trigger runs when a student changes from Active to another status. It changes that student's Active enrollments to Dropped.
- **Audit data types:** The audit table uses data types compatible with the corresponding enrollment columns.
- **Transaction control:** No COMMIT or ROLLBACK is included in the triggers or their supporting trigger logic. Transaction control is handled by the test scripts and the user.

## 4. Testing and Results

### Phase 0 – Setup and baseline

The audit table and sequence were created successfully.

The baseline checks showed:

- 13 enrollment grade mismatches.
- 0 course capacity violations.
- 0 student formatting violations.

These results provided the starting point for the later tests.

### Phase 1 – Support package

The support package and body compiled successfully.

The error tests returned the expected error codes:

- `-20103` for a full course.
- `-20104` for an invalid score.

Maintenance mode was tested as FALSE, TRUE, and then FALSE.

The utility tests also returned the expected results:

- `letter_grade(95)` returned A.
- `letter_grade(89.5)` returned B.
- `letter_grade(59.5)` returned F.
- `round_score(87.3)` returned 87.5.
- `round_score(87.2)` returned 87.

### Phase 2 – Validation triggers

The four validation triggers compiled without errors:

- `TRG_STUDENTS_VALIDATE`
- `TRG_ENROLLMENTS_BEFORE_INSERT`
- `TRG_ENROLLMENTS_SCORE`
- `TRG_COURSES_PROTECT`

The trigger status query showed the new triggers enabled.

### Phase 3 – Audit and cascade triggers

The remaining four triggers compiled without errors:

- `TRG_ENROLLMENTS_AUDIT`
- `TRG_STUDENTS_STATUS_CASCADE`
- `TRG_ENROLLMENTS_CAPACITY`
- `TRG_ENROLLMENTS_MAINTENANCE`

The trigger metadata confirmed that all eight new triggers were present and enabled.

### Phase 4 – Audit report package

`REPORT_PKG` and its body compiled successfully with no errors. The package was re-created with the `audit_report` procedure added.

The package provides an audit report that groups enrollment changes and displays the action, old and new values, user, and time. It also counts INSERT, UPDATE, and DELETE actions.

### Phase 5 – Go-Live tests

The Go-Live script tested the required rules. All tests G1 to G17 produced the expected results.

| Test | Result |
|---|---|
| G1 – Correct existing grade mismatches | PASS – 71 rows updated; mismatches changed from 13 to 0. |
| G2 – Student name and email formatting | PASS |
| G3 – Invalid email rejection | PASS – error `-20101`. |
| G4 – Invalid student status rejection | PASS – error `-20101`. |
| G5 – Enrollment defaults | PASS – enrollment ID 182, date 2026-12-01, status Active. |
| G6 – 500-level course GPA requirement | PASS – low GPA rejected with `-20109`. |
| G7 – Student status cascade | PASS – one Active enrollment changed to Dropped. |
| G8 – Non-Active student enrollment rejection | PASS – error `-20102`. |
| G9 – Course capacity protection | PASS – capacity set to 3 with 3 Active enrollments. |
| G10 – Reject enrollment beyond capacity | PASS – error `-20103`. |
| G11 – Reject capacity below active enrollment count | PASS – error `-20107`. |
| G12 – Score rounding and grade derivation | PASS – 87.3 stored as 87.5 with grade B. |
| G13 – Invalid score rejection | PASS – error `-20104`. |
| G14 – Direct grade change rejection | PASS – error `-20105`. |
| G15 – Prevent course deletion with enrollments | PASS – error `-20106`. |
| G16 – Maintenance mode | PASS – enrollment deletion blocked with `-20108`. |
| G17 – Audit logging | PASS – INSERT 1, UPDATE 73, DELETE 0. |

The enrollment ID in G5 was 182 because the enrollment sequence had already advanced before the test. It was not expected to restart at 76.

The audit report displayed the recorded enrollment changes, including the action, old and new values, user, and timestamp. Its totals matched the test output: 1 INSERT, 73 UPDATEs, and 0 DELETEs.

### Rollback verification after G17

After the tests, the script executed ROLLBACK and checked the database again.

The checks confirmed:

- Students: 50
- Enrollments: 75
- Score total: 6042
- Active enrollments: 75
- Audit rows: 0
- Courses: 15
- Course 115 capacity: 35
- Student 1049 status: Active
- Grade mismatches after rollback: 13

The before-and-after snapshots matched, and the script reported `Data restored after ROLLBACK: YES`. This confirms that the test changes were rolled back.

### Phase 5 – Trigger management

The trigger management script demonstrated disabling and re-enabling the audit trigger.

The audit row count was 0 before the test. An enrollment was updated while the audit trigger was disabled, and the audit row count remained 0. The transaction was rolled back and the trigger was enabled again.

The final checks showed:

- 21 database objects VALID.
- All 12 triggers ENABLED, including the four existing legacy triggers.
- Grade mismatches: 13.
- Capacity violations: 0.
- Student formatting violations: 0.

## 5. Answers to the Three README Questions

### Q1. What happened in the mutating-table experiment, and why does a statement-level trigger solve the problem?

I created a temporary row-level trigger that queried the `ENROLLMENTS` table while the same table was being modified. The test used an `INSERT ... SELECT` statement that attempted to insert two rows.

The trigger failed with `ORA-04091`, which means the table was mutating and could not safely be queried by that row-level trigger during the statement.

The statement-level capacity trigger solves this by checking the table after the INSERT statement has finished. At that point, the table is no longer mutating, so the trigger can safely count the active enrollments.

The screenshot of the two-row `INSERT ... SELECT` experiment showing the `ORA-04091` error and the cleanup of the temporary trigger is included in the PDF.

### Q2. Why is ALTER TRIGGER kept in a separate management script?

`ALTER TRIGGER` is a DDL statement, and Oracle performs an implicit commit around DDL operations.

If I had placed `ALTER TRIGGER` inside the Go-Live test script, it would have committed the test changes made before it. The final ROLLBACK would then not be able to restore those committed changes.

This is why trigger management is kept in `07_trigger_management.sql`, separate from the Go-Live test. The management script also runs ROLLBACK before re-enabling the audit trigger, so the test update is not left in the database.

### Q3. Which checks in Assignment 5's REGISTRAR_PKG overlap with the new triggers? Should they be removed or kept?

The `can_enroll` function in Assignment 5 already checks whether a student is Active, whether a course has seats available, and whether the student's GPA meets the requirement for a 500-level course.

These checks overlap with the new triggers:

- Student Active status – R3.
- Available course seats – R4.
- 500-level GPA requirement – R11.

The package also checks for duplicate enrollment. There is no corresponding duplicate-enrollment trigger in this assignment, so that package check is not redundant.

I would keep the package checks. They give users an early and friendly explanation when an enrollment is not allowed. The triggers provide another level of protection when someone changes the tables directly without calling the package.

However, the statement-level capacity trigger does not fully prevent two separate sessions from both taking the last available seat at the same time. Each session may not see the other session's uncommitted enrollment when it checks the count. Preventing that concurrency gap would require additional locking or another concurrency-control approach.

## 6. Challenges and Lessons Learned

One challenge was understanding the mutating-table error. The experiment helped show why a row-level trigger cannot query the same table while that table is being changed.

Another important lesson was understanding Oracle's implicit commits around DDL. Keeping trigger management separate from the Go-Live transaction protects the rollback test.

I also learned that triggers can enforce rules even when users bypass the application package, but they still need to be designed carefully for concurrency and session-specific behavior.

There was also a Git challenge because my local `main` branch had diverged from the class repository and had unrelated histories. I handled this by branching from `origin/main` and working on the assignment-specific branch instead of pushing directly to `main`.

## 7. Conclusion

This assignment helped me understand how database triggers can protect important Registrar rules directly in Oracle. The eight triggers handled validation, capacity, auditing, status changes, and maintenance mode.

The Go-Live tests G1 to G17 passed, and the rollback verification confirmed that the test data was restored. The separate management script also confirmed that the triggers could be disabled and re-enabled safely for maintenance testing.