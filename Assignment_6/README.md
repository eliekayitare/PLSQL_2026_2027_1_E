# Assignment 6: Guarding the Registrar Data with Triggers (INSY 8311)

Names: SINGIZWA Benitha 
 ID: 27908
Branch: `27908_Singizwa_Benitha_Assignment6`


In Assignment 4 and 5 the Registrar Module protected the data . A user who opens
SQL Developer and runs a plain `UPDATE` or `INSERT` bypassed every rule. This project moves the most
important rules (R1–R11)with eight triggers, one new package
(`trg_support_pkg`) and the Assignment 5 packages (`reg_util_pkg`, `reg_constants_pkg`,
`report_pkg`). Whatever way the data is changed, the rules hold.

## 1. Scripts

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `ENROLLMENT_AUDIT` + `ENROLLMENT_AUDIT_SEQ`, three baseline queries |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg` (error constants, `raise_error`, maintenance mode) + tests |
| `03_validation_triggers.sql` | 2 | `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect` + tests |
| `04_audit_cascade_triggers.sql` | 3 | `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance` + question 1 experiment + tests |
| `05_report_pkg_audit.sql` | 4 | `report_pkg` re-created with `audit_report` |
| `06_go_live_test.sql` | 5.1 | Go-Live test G1–G18 with plain SQL, ends with `ROLLBACK` |
| `07_trigger_management.sql` | 5.2 | list / disable / enable triggers, validity check, baseline again |


## 2. The eight triggers and the rules they enforce

| Trigger | Table | Timing / level | Events | Rules |
|---|---|---|---|---|
| `trg_students_validate` | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| `trg_enrollments_score` | ENROLLMENTS | BEFORE / row | INSERT OR UPDATE OF score, grade | R5, R6 |
| `trg_courses_protect` | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |
| `trg_enrollments_audit` | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| `trg_students_status_cascade` | STUDENTS | AFTER / row, WHEN | UPDATE OF status | R8 |
| `trg_enrollments_capacity` | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| `trg_enrollments_maintenance` | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |

Every error goes through `trg_support_pkg.raise_error(trg_support_pkg.c_err_...)`.

## 3. How the triggers work together

### Order in which they fire for an `INSERT` on ENROLLMENTS

1. **`trg_enrollments_maintenance`** – BEFORE statement (R10). Once per statement. If maintenance mode is on, the statement stops here (-20108) before anything is read.
2. **`trg_enrollments_before_insert`** – BEFORE row (R2, R3, R11). Fills date and status, checks that the student is Active (-20102) and the GPA for 500-level courses (-20109).
3. **`trg_enrollments_score`** – BEFORE row (R5, R6). Declared `FOLLOWS trg_enrollments_before_insert`, so the order of the two BEFORE row triggers is fixed and not left to Oracle. Checks the score range (-20104), rounds it and derives the grade.
4. The row is inserted (the foreign keys and other constraints are checked by Oracle).
5. **`trg_enrollments_audit`** – AFTER row (R7). Writes the `I` row with the final values (after rounding and grade derivation).
6. **`trg_enrollments_capacity`** – AFTER statement (R4). Once the whole statement is done, counts Active enrollments per course; if a course is over `max_students` it raises -20103 and the **whole statement is undone**, including the audit rows written in step 5.

For an `INSERT ... SELECT` of several rows, steps 2–5 repeat for every row and steps 1 and 6 run once.

### Chain for `UPDATE students SET status = 'Suspended'`

`trg_students_validate` (BEFORE row: status is valid) → the row is updated → `trg_students_status_cascade`
(AFTER row, its `WHEN` clause is true only for *Active → other*) → inside it `UPDATE enrollments SET status = 'Dropped'`
fires, for that new statement, `trg_enrollments_maintenance` (so maintenance mode also blocks the cascade),
`trg_enrollments_audit` (one `U` row per dropped enrollment) and `trg_enrollments_capacity`
(`UPDATE OF status`). `trg_enrollments_score` does not fire, because `score` and `grade` are not in the `SET` list.

### Why is trigger management separate from Go-Live?

`ALTER TRIGGER` is DDL and implicitly commits pending changes. In the management test, I rolled back the update before turning the audit trigger back on. Putting those `ALTER TRIGGER` commands in script 07 lets script 06 roll back all its test changes together.

### Which Assignment 5 checks are duplicated?

The triggers now enforce the Active-student, course-capacity, and 500-level GPA rules for enrollment inserts. Package checks can give earlier feedback to callers. Keeping both implementations requires keeping their rules in sync.

## 4. SQL baseline (Phase 0.2): rows returned before the triggers

| Query | Rows returned |
|---|---|
| 1. Grade mismatches | **13**  |
| 2. Capacity check (over capacity) | **0** |
| 3. Formatting check (e-mail / names) | **0** |


## 5. README questions

### Question 1 (Phase 3): why is the capacity check not in `trg_enrollments_before_insert`?

I first wrote R4 in a BEFORE INSERT  trigger (the temporary `trg_demo_capacity_row` in `04_audit_cascade_triggers.sql`): it counts the Active enrollments of `:NEW.course_id` in ENROLLMENTS
and compares them with `max_students`. A single `INSERT ... VALUES` works, but this multi-row statement

```sql
INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT enrollment_seq.NEXTVAL, s.student_id, 115 FROM students s WHERE ... AND ROWNUM <= 2;
```

fails with

```
ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_DEMO_CAPACITY_ROW", line 4   (line number may differ)
```

**What it means.** While a multi-row statement is running, the table is in the middle of a change: some rows are already inserted, others not. Oracle does not let a row trigger.
It raises ORA-04091 instead of giving a wrong answer.

**Why the statement-level trigger solves it.** `trg_enrollments_capacity` is AFTER INSERT. It runs once, after rows of the statement are in the table, so the table is no longer mutating and it can run
one `GROUP BY ... HAVING` query that sees the final situation of every course. If a course is over `max_students`, `raise_error(c_err_course_full)` undoes the whole statement, all rows included, so two students can never be
inserted into the last free seat. The same statement with the statement trigger gives `ORA-20103: Course is full: ...` and the rows are not inserted.

### Question 2 (Phase 5): what does it mean that `ALTER TRIGGER` is DDL, and why is trigger management outside the Go-Live script?

Every DDL statement (`CREATE`, `ALTER`, `DROP`, …) performs an **implicit COMMIT before and after** it runs. If `ALTER TRIGGER trg_enrollments_audit DISABLE` were executed in the middle of the Go-Live test, all
the changes made by G1–G9 up to that point would be committed permanently and the final `ROLLBACK` could not undo them: the database would keep the test data (71 updated rows, a new student, a new enrollment, a changed
`max_students`) and G18 ("everything is back as before") would fail. The test also must be one single transaction that I can repeat with identical results. That is why `07_trigger_management.sql` is a separate
script for the administrator: it makes sure that nothing is pending before an `ALTER`, does its own `ROLLBACK` before enabling the trigger again, and is run after the Go-Live test is finished.

### Question 3 (Phase 5): which checks of `registrar_pkg` became redundant?

`can_enroll` in `registrar_pkg` checks, besides *student/course not found* and *already enrolled*, three things that the triggers now enforce for every statement:
**student not Active** (R3, trigger `trg_enrollments_before_insert`), **course full** (R4, `trg_enrollments_capacity`) and **GPA too low for 500-level** (R11, `trg_enrollments_before_insert`).
The range check and the rounding in `record_score` (R5) and the grade it calculates (R6) are done by `trg_enrollments_score` as well.

**I would keep them.** (1) The triggers refuse a statement with an exception, while the module is designed to *answer* the user with a friendly `Rejected: COURSE FULL` message and to **log the rejection**
in `REGISTRAR_LOG` (`ENROLL_REJECTED`); only the package can do that, a trigger cannot write a log row that survives the rollback of the failed statement. (2) The check in the package avoids an insert that is certain to fail,
so the database does not do work and rolls it back. (3) Defence in depth: the package is the polite front door, the triggers are the locked door. If somebody disables a trigger for maintenance (script 07), the module still refuses
bad enrollments. (4) Checks such as *student not found*, *course not found* and *ALREADY ENROLLED* are not covered by a trigger at all (the foreign keys / unique constraint only give ORA errors), so `can_enroll` must stay anyway.
The price is that a rule exists twice; to reduce that risk both use the same constants (`reg_constants_pkg`), and the Go-Live test proves that the triggers alone are enough. A change in a rule must be made in both places.

## 6. Lessons learned

- A trigger is the only place where a rule really cannot be bypassed: the module can be skipped, the table cannot.
- Row-level and statement-level triggers are not interchangeable: a rule that needs other rows of the same table (R4) belongs in a statement-level trigger, a rule about one row belongs in a row-level one.
- Putting error numbers and messages into one package keeps every trigger short and the messages uniform.
- A failed statement is undone completely (rows and audit rows), but the rest of the transaction is kept; that is what lets the Go-Live test continue after each expected error.
- DDL ends the transaction, so administration scripts and test scripts must be kept apart.

## 7. Challenges faced

- Knowing which trigger may read which table without ORA-04091, and moving R4 to a statement-level trigger.
- Making `trg_students_validate` strict for new data without breaking `recalculate_gpa` on old rows (`UPDATING('COLUMN')`).
- Writing a Go-Live test whose expected counts (71 and 73) are derived with SQL instead of typed, and making the maintenance mode switch off in every path.
- Keeping `report_pkg` complete: the A5 routines had to be re-created together with `audit_report`.
