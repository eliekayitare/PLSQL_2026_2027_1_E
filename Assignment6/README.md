# Assignment 6: Triggers for the Registrar Module

**Student:** Munyemana Umuhoza Delice Christella | **ID:** 28208
**Branch:** `28208_munyemana_umuhoza_delice_christella_assignment6`

## What this project is about

The Registrar Module went live, but staff could still open SQL Developer and change `ENROLLMENTS` and `STUDENTS` directly. My Assignment 5 procedures can't stop that, because a person who writes plain SQL never calls them. So I moved the rules (R1 to R11) into the database itself, using triggers. Now it does not matter how the data is changed: the rules still hold.

## How to run the scripts

Run them in this order, one file at a time (File > Open, then F5):

| File | What it does |
|---|---|
| `01_setup_and_baseline.sql` | Audit table, sequence, and the three baseline queries |
| `02_trg_support_pkg.sql` | Error codes, `raise_error`, maintenance mode, with a short test |
| `03_validation_triggers.sql` | The four BEFORE row triggers (R1, R2, R3, R5, R6, R9, R11) |
| `04_audit_cascade_triggers.sql` | Audit, cascade, capacity and maintenance triggers (R4, R7, R8, R10) |
| `05_report_pkg_audit.sql` | `report_pkg` with the new `audit_report` procedure |
| `06_go_live_test.sql` | The Go-Live test (G1 to G18), ends with a ROLLBACK |
| `07_trigger_management.sql` | For the DBA: list, disable, enable, and check everything is valid |

`06` and `07` are kept apart on purpose (see question 2 below). Script `01` drops the audit table and sequence first, so every script can be run again without errors.

## Phase 0: baseline before any trigger

I ran three plain SQL queries on the original data:

| Query | Rows returned |
|---|---|
| Grade mismatches (R5) | **13** |
| Capacity check (more Active enrollments than `max_students`) | **0** (an empty result is a valid answer: no course is over capacity) |
| Formatting check (e-mail case, name case) | **0** |

So the old data was mostly clean, but 13 enrollments had a letter grade that did not match the score (for example enrollment 2: score 88 but grade A, which should be B).

## How the triggers work together

There are 8 triggers on 3 tables:

| Trigger | Table | Timing / level | Rules |
|---|---|---|---|
| `trg_students_validate` | STUDENTS | BEFORE / row | R1 |
| `trg_students_status_cascade` | STUDENTS | AFTER / row (with WHEN) | R8 |
| `trg_enrollments_maintenance` | ENROLLMENTS | BEFORE / statement | R10 |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row | R2, R3, R11 |
| `trg_enrollments_score` | ENROLLMENTS | BEFORE / row | R5, R6 |
| `trg_enrollments_audit` | ENROLLMENTS | AFTER / row | R7 |
| `trg_enrollments_capacity` | ENROLLMENTS | AFTER / statement | R4 |
| `trg_courses_protect` | COURSES | BEFORE / row | R9 |

They share one helper package, `trg_support_pkg`, which holds the error code constants, the `raise_error` procedure and the maintenance mode switch. The score trigger also reuses `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade` from Assignment 5, so the grade rule is written in one place only.

A nice example of them working together is R8. When a student stops being Active, `trg_students_status_cascade` sets his or her Active enrollments to Dropped. That update is a normal update on `ENROLLMENTS`, so it fires the enrollment triggers too: the maintenance check runs, the audit trigger writes a row for each dropped enrollment, and the capacity check runs after the statement.

### Order in which the triggers fire for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` (BEFORE, statement): runs once, and stops everything if maintenance mode is on.
2. `trg_enrollments_before_insert` (BEFORE, row): fills in the date and status, then checks the student status and the GPA.
3. `trg_enrollments_score` (BEFORE, row): checks the score range, rounds it, and derives the grade. It has `FOLLOWS trg_enrollments_before_insert`, so this order is fixed and not left to chance.
4. The row is inserted. The foreign keys are checked by Oracle.
5. `trg_enrollments_audit` (AFTER, row): writes the audit row.
6. `trg_enrollments_capacity` (AFTER, statement): once the whole statement is done, it counts the Active enrollments per course. If a course is over its limit, it raises an error and Oracle undoes the whole statement.

## Design decisions

- **One place for errors.** Every trigger calls `trg_support_pkg.raise_error` with a constant such as `c_err_course_full`. I never typed an error number inside a trigger, so all messages have the same format.
- **No COMMIT or ROLLBACK** in any trigger or in any procedure a trigger calls. The transaction belongs to the person running the statement.
- **Row-level triggers never read their own table.** They only read other tables (`STUDENTS`, `COURSES`). The rules that need to look at other rows of `ENROLLMENTS` (capacity) are in a statement-level trigger.
- **Statement level for maintenance mode.** The rule is about the whole statement, not one row. It runs once, before any row is touched, and it also blocks a statement that would change 0 rows, which a row trigger would never see.
- **Validate only what is written.** `trg_students_validate` checks the status and e-mail only on INSERT or when those columns are updated. This way, a normal update such as changing the GPA is not blocked by some old bad data in another column.
- **A student with no GPA counts as 0** for the 500-level rule, the same choice I made in Assignment 5.
- **Unknown student or course.** `trg_enrollments_before_insert` does not repeat the check, it lets the foreign key give the error, as the assignment asks.
- **Values are not hardcoded in the middle of the logic.** Statuses, the 3.0 GPA and the 0 to 100 range are constants at the top of each trigger. The only exception is the `WHEN` clause in the cascade trigger, because Oracle only allows plain literals there.
- **Simple audit trigger.** I copy the values into variables first and then do one plain INSERT, which is easier to read and to explain.
- **Go-Live test in one transaction.** All 18 tests use plain SQL, run in one transaction, and end with a ROLLBACK. IDs such as the G5 enrollment are found with SQL, not typed.

## Go-Live test results

All **18 tests passed** (`Tests passed: 18, failed: 0`). The numbers differ slightly from the expected column because my database has a different amount of data:

- **G1:** 66 rows updated instead of 71. The statement only touches enrollments that have a score, and mine has 66. The grade mismatches went from 13 to 0.
- **G17:** U = 68 instead of 73. That is 66 (G1) + 1 (G7 cascade) + 1 (G12). The expected 73 is 71 + 1 + 1.
- **G18:** 70 enrollments instead of 75. The database started with 70 and came back to exactly 70 after the ROLLBACK (50 students, course 115 at 35 seats, no audit rows).

After the ROLLBACK, the grade mismatch query shows 13 rows again, because the G1 repair was undone. The triggers fix a grade only when its row is updated, they don't clean old data by themselves. In the audit report, enrollment 59 shows two similar `U` lines. The second one is the G7 cascade (Active to Dropped); the report line shows only score and grade, so it looks like a duplicate.

## Questions

### Question 1 (Phase 3): the capacity check inside the row trigger

I first tried to put the capacity check of R4 in a BEFORE INSERT row trigger. The check was a simple count of the Active enrollments of the course. I tested it with a temporary copy of the trigger, so my real trigger stayed clean, and I ran an `INSERT ... SELECT` that inserts two rows. Oracle answered with **ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it** (screenshot in the PDF).

**What it means:** while a statement is still changing the table, the table is half changed. A row trigger that reads the same table would see a result that depends on how far the statement has got, so Oracle refuses to let it.

**Why the statement-level trigger solves it:** `trg_enrollments_capacity` runs AFTER the whole statement is finished, so `ENROLLMENTS` is stable and can be counted safely. It runs one `GROUP BY ... HAVING` query for all courses. If any course is over its `max_students`, it raises `c_err_course_full`, and Oracle undoes the entire statement. This worked in the Go-Live test (G10): the insert was refused and the row count stayed the same.

### Question 2 (Phase 5): ALTER TRIGGER and DDL

`ALTER TRIGGER` is a DDL statement, and Oracle commits automatically before and after every DDL statement. So any uncommitted changes in my session would be committed silently, and a later ROLLBACK could not undo them. The Go-Live test works with test data that must disappear, and it ends with a ROLLBACK. If it contained an `ALTER TRIGGER`, the test data would be committed and stay in the tables. That is why trigger management is kept in its own script (`07`), run after the test. Even there I did the disable, the test update and the enable in a safe order: the trigger was disabled when nothing was uncommitted, and the test update was rolled back before I enabled it again.

### Question 3 (Phase 5): checks in my Assignment 5 `registrar_pkg`

The checks for R3 (the student must be Active), R4 (the course must have a free seat) and R11 (GPA of at least 3.0 for 500-level courses) are now redundant in effect, because the triggers enforce them for every way of changing the data, including the package itself.

I would **keep** them. My reasons:

- The package can stop earlier and give a friendlier message, before any row is touched.
- A DBA can disable a trigger with `ALTER TRIGGER`. The package check is a second layer if that happens.
- If the package is moved to another database where the triggers are not installed yet, it still protects the data.

The cost is that each rule now lives in two places, so if a rule changes (for example the minimum GPA), I have to change it twice. To reduce that risk, the package should use the same constants as the triggers, and the triggers stay the final word.

## Lessons learned

- A rule written in a procedure only protects people who call the procedure. A rule written as a trigger protects the data itself. That is a big difference.
- The mutating table error (ORA-04091) is annoying at first, but it made me think about when a check should run. "After the statement" is the answer for rules that look at other rows.
- Using `FOLLOWS` made the firing order something I can explain, not something I hope for.
- Small details matter: for example `ROLLBACK` in the test, and switching maintenance mode off again even when a test fails. The maintenance flag is a package variable, so it only exists in my own session. That is exactly how the assignment asks for it, but it also means it does not lock other people's sessions.
- A trigger that does not compile is dangerous: the whole table stops working.

## Challenges I faced

- **A broken audit trigger.** My first version of `trg_enrollments_audit` did not compile (PLS-00103). Because an invalid trigger stops every INSERT, UPDATE and DELETE on its table, the whole test failed with ORA-04098. I rewrote it more simply, with variables and one plain INSERT, and it compiled.
- **Running a script twice.** Script `01` failed the second time with ORA-00955 (name already used). I fixed it with two small blocks at the top that drop the objects first and ignore the error if they don't exist.
- **Listing only my triggers.** At first my `USER_TRIGGERS` query also showed three triggers from other exercises (`TRG_UPDATE_SALARY`, `TRG_DELETE_SALARY`, `TRG_DELETE_STUDENT`). I changed the query to list my 8 triggers by name.
- **Git.** The class repository is big (about 730 MB), so the clone was slow. My first commit was empty because I had pasted the code in SQL Developer but not saved it into the file in the repo. I also noticed that another student's file showed as deleted in `git status`, so I restored it and added my files by name only, never with `git add .`.

## Submission

Everything is in the `Assignment6` folder on my branch `28208_munyemana_umuhoza_delice_christella_assignment6`. The PDF report (`28208_munyemana_umuhoza_delice_christella_assignment6.pdf`) has the code of every object, a screenshot of every test output, and the completed "Actual result" column of the Go-Live table.
