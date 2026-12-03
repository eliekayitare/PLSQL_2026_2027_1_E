# Assignment 6: Guarding the Registrar Data

**Course:** INSY 8311 - Database Development with PL/SQL  
**Name:** Obay Eljinaid Benoof Abbas  
**Student ID:** 28801  
**Branch:** `28801_obay_abbas_assignment6`

## What I built

In Assignments 4 and 5, I built the Registrar Module with procedures and packages. Those rules only run when someone uses the module. A user could still change `STUDENTS` or `ENROLLMENTS` directly in SQL Developer.

In this assignment, I added triggers so the rules also run when someone changes the tables with plain SQL.

Run these scripts in this order:

| Script | Phase | What it does |
|---|---:|---|
| `01_setup_and_baseline.sql` | 0 | Creates the audit table and sequence, then runs the three baseline checks. |
| `02_trg_support_pkg.sql` | 1 | Adds shared error codes, the `raise_error` procedure, and maintenance mode. |
| `03_validation_triggers.sql` | 2 | Adds four BEFORE row triggers to check and clean data. |
| `04_audit_cascade_triggers.sql` | 3 | Adds the audit, cascade, capacity, and maintenance triggers. |
| `05_report_pkg_audit.sql` | 4 | Adds `audit_report` to `report_pkg`. |
| `06_go_live_test.sql` | 5 | Runs the Go-Live checks G1 to G18. |
| `07_trigger_management.sql` | 5 | Shows the trigger status and tests how the DBA can manage a trigger. |

## How the triggers work together

I kept each trigger focused on one job.

- `trg_support_pkg` stores the error codes and builds the error messages. Triggers use its `raise_error` procedure.
- `reg_util_pkg` from Assignment 5 provides `round_score` and `letter_grade`. The triggers reuse these functions.
- The BEFORE row triggers clean values and check rules R1, R2, R3, R5, R6, R9, and R11 before a row is saved.
- The audit trigger runs AFTER each row change and saves the old and new values (R7).
- The status cascade trigger changes a student's Active enrollments to `Dropped` when the student is no longer Active (R8).
- The capacity and maintenance triggers run once for the whole statement (R4 and R10).

When a student changes from Active to another status, the cascade trigger updates that student's enrollments. Those enrollment updates also run the enrollment triggers and are recorded in the audit table.

### What happens when an enrollment is inserted

1. The maintenance trigger checks the statement first. It blocks the insert if maintenance mode is on.
2. The BEFORE row triggers set a missing date and status, check the student's status and GPA, then round the score and set the grade. Oracle may run these two triggers in either order; they do not depend on each other.
3. Oracle saves the enrollment row.
4. The audit trigger records the change.
5. The capacity trigger checks the course after the statement finishes. If the course is over capacity, Oracle cancels the whole statement.

## Baseline results

Before I created the triggers, the three checks found:

| Check | Rows |
|---|---:|
| Grade mismatches | 13 |
| Courses over capacity | 0 |
| Students with formatting problems | 0 |

After the tests, `07_trigger_management.sql` returned the same counts: 13, 0, and 0. This is expected. The Go-Live script ends with `ROLLBACK`, so it restores the original data. Test G1 fixed the grade mismatches while the test was running, but the rollback brought the original rows back.

## Design choices

- The audit table has no foreign keys. I want to keep audit history even after an enrollment is deleted.
- A student may have no e-mail address. If an e-mail is present, the trigger checks its format.
- For a 500-level course, a missing GPA counts as below 3.0.
- The trigger reads the course level from the course code, such as `CS501`. It does not use a hard-coded course list.
- The capacity check runs after the statement. A row trigger cannot read the table that it is changing.
- The maintenance check also runs once before the statement starts.
- The audit trigger runs after each row, so it records the final score and grade.
- The maintenance flag is private to the package and starts as `FALSE`. The flag belongs to the database session.
- No trigger or trigger-called procedure uses `COMMIT` or `ROLLBACK`.
- `trg_courses_protect` checks for enrollments before deleting a course. This gives a clear `-20106` message instead of the foreign-key error `ORA-02292`.

## Questions from the assignment

### Question 1: Why must the capacity check be statement-level?

I first put the capacity check inside the row trigger `trg_enrollments_before_insert` and tested an `INSERT ... SELECT` that added two rows. Oracle returned `ORA-04091`, which means the trigger tried to read `ENROLLMENTS` while the same statement was changing it.

The statement-level trigger runs after the statement finishes, so it can safely check the table. If the course is over capacity, it raises an error and Oracle cancels the whole statement. The PDF includes screenshots of the failed row-level test and the working statement-level test.

### Question 2: Why is trigger management separate from Go-Live?

`ALTER TRIGGER` is a DDL command. Oracle commits pending changes before and after DDL, so a later `ROLLBACK` cannot undo those changes. The Go-Live test must end with a rollback, so I run trigger management separately in `07_trigger_management.sql`.

### Question 3: Should the checks in `registrar_pkg` be removed?

The triggers now enforce R3, R4, and R11 even when someone changes a table directly. I would keep the same checks in `registrar_pkg` too. The procedure can give the user a clear message before doing other work, and it is a second check if a trigger is disabled. The trigger protects the table; the procedure protects the module's workflow.

The checks should use the shared error codes where possible, so the messages stay consistent.

## What I learned

- Keep auto-commit off during tests that use `ROLLBACK`.
- `CREATE`, `DROP`, and `ALTER` commit changes, so do not run them inside the Go-Live transaction.
- Run each test block once in the same session. If I make a mistake, roll back before starting again.
- Select the full statement before running part of a script.
- Clear Script Output before taking a screenshot.
- A row trigger must not read the table it is changing. Checks that need other rows belong in a statement trigger.

## Problems I fixed

- My database had 76 enrollments instead of 75, including an old test row. Course 115 also had 3 seats instead of 35. I removed the extra test row and restored the course capacity before the final run.
- The score trigger was missing at first. I added it, compiled it, and ran the tests again.
- G7 and G17 failed in an early run because student 1049 was still `Suspended`. I set the student back to `Active` and ran the tests again.
- I first saved one file with the wrong name and used a folder name with a space. I corrected the file and folder names.
- I once ran only part of a script. That caused a syntax error and an incomplete query. I selected the full script and ran it again.
- My first Question 1 insert used students who were already in the course. I added `NOT EXISTS` to the query.
- Some output lines were too wide for a screenshot, so I used `COLUMN ... FORMAT` where needed.

## Final Go-Live result

All 18 Go-Live tests passed. After `ROLLBACK`, the database was back to 75 enrollments, 50 students, 35 seats for course 115, and no audit rows. The PDF report has the test results and screenshots.
