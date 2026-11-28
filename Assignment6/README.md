# INSY 8311 – Assignment 6: Guarding the Registrar Data (Triggers)

**Student:** Kavumbagu Nicolas | **ID:** 28289
**Branch:** `28289_nicolas_kavumbagu_assignment6` | **Folder:** `Assignment6`
**Database:** Oracle XE, XEPDB1, user `LECTURER`

## Files (run in this order)

| File | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `ENROLLMENT_AUDIT` table, `ENROLLMENT_AUDIT_SEQ`, three baseline queries |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg` (error codes, `raise_error`, maintenance mode) and its test block |
| `03_validation_triggers.sql` | 2 | `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect` |
| `04_audit_cascade_triggers.sql` | 3 | `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance`, plus the temporary experiment trigger for question 1 |
| `05_report_pkg_audit.sql` | 4 | `report_pkg.audit_report` |
| `06_go_live_test.sql` | 5 | Go-Live test G1 to G18, one transaction, ROLLBACK |
| `07_trigger_management.sql` | 5 | Trigger management script |
| `28289_nicolas_kavumbagu_assignment6.pdf` | – | Report: code, screenshots, "Actual result" table |

## Phase 0 baseline: rows returned

| Query | Rows returned |
|---|---|
| 1. Grade mismatches | 13 |
| 2. Capacity check | 0 (empty result) |
| 3. Formatting check | 0 |

The same three queries, run again at the end of `07_trigger_management.sql`, returned 13, 0 and 0.

## Rules and the objects that enforce them

| Rule | Enforced by | Error |
|---|---|---|
| R1 | `trg_students_validate` | -20101 |
| R2 | `trg_enrollments_before_insert` | – |
| R3 | `trg_enrollments_before_insert` | -20102 |
| R4 | `trg_enrollments_capacity` | -20103 |
| R5 | `trg_enrollments_score` (uses `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade`) | -20104 |
| R6 | `trg_enrollments_score` | -20105 |
| R7 | `trg_enrollments_audit` | – |
| R8 | `trg_students_status_cascade` | – |
| R9 | `trg_courses_protect` | -20106 / -20107 |
| R10 | `trg_enrollments_maintenance` and `trg_support_pkg` | -20108 |
| R11 | `trg_enrollments_before_insert` | -20109 |

## Go-Live test and the IDs

`06_go_live_test.sql` uses the IDs written in the assignment table (students 1001–1050, courses 101–115, enrollments 1–75). My tables hold students 1061–1110, courses 121–135 and enrollments 395–469 (70 rows, 66 with a score). Several tests therefore did not find their target row. The full Actual result column and the reason for every difference are in the PDF.

Summary of what I observed: G2, G3 and G16 behaved as expected. G1 updated 66 rows instead of 71. G4, G11, G13, G14 and G15 raised no error because their target row does not exist (0 rows affected, so no row-level trigger ran). G5, G6, G8 and G10 raised ORA-02291 from the foreign keys because their student or course does not exist. G7 and G9 updated 0 rows, and G12 hit ORA-01403 because G5 inserted nothing. G17 showed U = 66 only. After the ROLLBACK, G18 showed 70 enrollments, 50 students, no course 115 and 0 audit rows.

## Order in which triggers fire for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` (BEFORE, statement)
2. `trg_enrollments_before_insert` and `trg_enrollments_score` (BEFORE, row; both fire once per row, Oracle does not guarantee which of the two goes first)
3. the foreign-key and other constraint checks
4. `trg_enrollments_audit` (AFTER, row)
5. `trg_enrollments_capacity` (AFTER, statement)

---

## Design decisions

I split the rules by the moment they have to be checked. Rules that only look at the row being written (R1, R3, R5, R6, R11) are BEFORE row-level triggers, so a bad row is rejected before it is stored. The audit rule (R7) is an AFTER row-level trigger, because I only want to log changes that actually went through, and by then the foreign keys have already passed. The capacity rule (R4) has to count other rows of the same table, so it is an AFTER statement-level trigger (see question 1).

All error codes and the maintenance-mode flag sit in one package, `trg_support_pkg`. That way every trigger raises its error through `raise_error` with the same code, and the numbers (-20101 to -20109) are defined in one place instead of being repeated in each trigger.

`trg_enrollments_score` calls `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade` from Assignment 5 instead of copying the grading logic. If the grading scale changes, only one package needs to change.

`trg_enrollments_before_insert` does not raise its own error when the student or course is not found. It leaves that case to the foreign keys, which is why G5, G6, G8 and G10 ended with ORA-02291 on my data. Checking this twice would only produce a second error for the same problem.

## Lessons learned

- A row-level trigger cannot safely read the table it is firing on. The mutating-table error (ORA-04091) forced me to think about *when* a check runs, not only *what* it checks.
- `ALTER TRIGGER` is DDL and commits. A script that mixes DDL with a test that is supposed to be rolled back will quietly lose the rollback.
- The test script has to match the data. The assignment's IDs did not exist in my tables, so many tests ended with "no error raised" or a foreign-key error. These results are correct for my data, but they do not prove the rule works. A test that finds no row proves nothing about the trigger.
- Reading the output carefully matters. G18 showed 51 students and 66 audit rows, and that was the clue that the ROLLBACK had not worked.

## Challenges I faced

1. **The ROLLBACK did not restore the data on my first run of `06`.** G18 showed 51 students and 66 audit rows instead of 50 and 0, and there was no "Rollback complete." line. The `ALTER TRIGGER ... DISABLE` at the start of `07` is DDL, so it committed everything from the Go-Live test (the extra student, the 66 audit rows and the corrected grades). I restored the data with a one-time cleanup block that I did not save in any assignment file. Then I ran `06` and `07` again, each as a whole file, and G18 showed 70, 50, empty and 0.
2. **The assignment's IDs did not exist in my tables.** My data has students 1061–1110, courses 121–135 and enrollments 395–469, while the tests use 1001–1050, 101–115 and 1–75. This gave ORA-02291 in G5, G6, G8 and G10, "0 rows updated" in G7 and G9, "no error raised" in G4, G11, G13, G14 and G15, and ORA-01403 in G12. G1 updated 66 rows instead of 71 because only 66 of my 70 enrollments have a score. I kept the assignment's IDs and explained each difference in the PDF instead of changing the test.
3. **Package overwrite risk.** `05_report_pkg_audit.sql` re-creates `report_pkg`, so it must contain the Assignment 5 members as well as `audit_report`. A version with only `audit_report` replaces the other members when it runs.

## README question 1 – capacity check inside the row-level trigger (Phase 3)

ORA-04091 means "table is mutating, trigger/function may not see it". A row-level trigger fires while the statement is still changing the table. If that trigger runs a query on the same table, for example `SELECT COUNT(*) FROM enrollments` to check capacity, Oracle refuses, because the table is half-changed and the count could differ depending on which rows have been processed. I reproduced this with the temporary experiment trigger in `04_audit_cascade_triggers.sql`, and the error is in the PDF, section 4.

A statement-level AFTER trigger fires once, after all the rows of the statement have been written, and it is not tied to one row. At that point the table is no longer mutating, so `trg_enrollments_capacity` can count the enrollments per course and compare them with the seats. If a course is over capacity, it raises -20103 and the whole statement is rolled back.

## README question 2 – ALTER TRIGGER is DDL (Phase 5)

A DDL statement such as `ALTER TRIGGER` commits the current transaction before and after it runs. So any uncommitted changes in my session become permanent, and a later `ROLLBACK` cannot undo them. This is exactly what happened to me on the first run: the `ALTER TRIGGER ... DISABLE` at the start of `07` committed the Go-Live changes, so the data was not back to normal.

Because of this, trigger management is kept in its own script (`07`) and out of the Go-Live test (`06`). `06` has to stay one transaction that ends with `ROLLBACK` so the database is unchanged afterwards, and `07` can be run only after that.

## README question 3 – redundant checks in `registrar_pkg` (Phase 5)

Now that R3, R4 and R11 are enforced by triggers, the matching checks inside `registrar_pkg` are redundant: they test the same condition that the trigger will test again on the same insert. The trigger is the stronger place for the rule, because it also applies to inserts that do not go through the package (for example a direct `INSERT` from SQL Developer), and the package check cannot cover those.

I would keep the package checks that give the caller a clearer, earlier message, and treat them as a convenience only, not as the enforcement. I would remove any check that does exactly the same work as the trigger and adds nothing, such as a second capacity count, because two copies of one rule have to be changed together and can drift apart. For the capacity rule in particular, the package check can also be wrong under concurrent users, while the trigger is the final check.

*(Note: this answer is based on the rule numbers above. I have not reread the Assignment 5 `registrar_pkg` source, so check the names of the checks against it before submitting.)*
