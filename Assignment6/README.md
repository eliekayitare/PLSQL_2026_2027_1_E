# Assignment 6 – Guarding the Registrar Data (Triggers)

**Author:** Marwan Essameldin  
**Student ID:** 28860  
**Branch:** `28860_marwan_essameldin_assignment6`  
**Schema:** `lecturer` on `XEPDB1`

## 1. Baseline results (Phase 0)

The baseline queries were run before the trigger project was applied.

| Query | Rows returned | Meaning |
|---|---:|---|
| Grade mismatches | 12 | Twelve stored grades did not match their scores. |
| Capacity check | 0 | No course was over capacity. |
| Formatting check | 0 | No student name or email formatting problems were returned. |

After the Go-Live test was rolled back, the baseline queries returned **12 / 0 / 0** again. This is expected: the Go-Live changes were used for testing and then rolled back, restoring the original data.

During G1, the update processed 66 rows with non-NULL scores and the mismatch check returned 0 rows. This is the result during the test, not the post-rollback baseline.

## 2. How the triggers work together

The BEFORE row-level triggers validate incoming values and enforce the applicable student, enrollment, score, grade, and course rules before a row is accepted. The AFTER row-level audit trigger records the old and new values for changes to ENROLLMENTS. A separate student-status cascade trigger handles the related enrollment changes when a student's status changes. The AFTER STATEMENT capacity trigger checks the resulting enrollment counts after the DML statement has finished. The maintenance trigger checks the maintenance flag at statement level and blocks INSERT, UPDATE, or DELETE while maintenance mode is enabled. Trigger errors are raised through `trg_support_pkg.raise_error` and the package's named error constants.

### Firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` fires **BEFORE STATEMENT** and checks maintenance mode.
2. `trg_enrollments_before_insert` and `trg_enrollments_score` fire **BEFORE EACH ROW**. Their relative order is not guaranteed unless an explicit ordering clause such as `FOLLOWS` is defined.
3. Oracle inserts the row if the BEFORE checks succeed.
4. `trg_enrollments_audit` fires **AFTER EACH ROW** and records the change.
5. `trg_enrollments_capacity` fires **AFTER STATEMENT** and checks capacity across the affected course data.

The student-status cascade is a separate path: it is activated by a relevant update to STUDENTS, rather than being a stage in every ENROLLMENTS insert.

## 3. Design decisions

- Shared error numbers and messages are kept in `trg_support_pkg` so triggers use consistent errors rather than hard-coded numbers.
- The maintenance-mode flag is controlled through package procedures, while its internal state is kept private to the package.
- Capacity validation is statement-level because checking other rows in ENROLLMENTS from a row-level trigger can cause the mutating-table error. A statement-level check can examine the completed statement's result.
- Audit work is performed after row changes so the audit record can capture the old and new values.
- The triggers do not issue `COMMIT` or `ROLLBACK`. Transaction control remains with the caller so a multi-step test can be rolled back as one unit.
- The DBA trigger-management script is separate from the Go-Live test because `ALTER TRIGGER` is DDL and performs implicit commits.

## 4. Question 1 – Why not check capacity in a row-level trigger?

A row-level trigger that queries ENROLLMENTS while an INSERT or UPDATE on that same table is still in progress can encounter ORA-04091 (the mutating-table error). Oracle prevents the row trigger from querying the table while it is being changed because the trigger could see an incomplete state. The capacity rule therefore belongs in an AFTER STATEMENT trigger. At that point the row operation has finished, and the trigger can aggregate enrollment counts for the affected courses. If the capacity rule fails, the statement raises the package-defined error and the statement's changes are not accepted.

The SQL Developer screenshot supplied with this report shows the original counts and the G1–G4 Go-Live output. It is not an ORA-04091 demonstration, so it is not presented as evidence of that particular error.

## 5. Question 2 – What does ALTER TRIGGER mean for uncommitted work?

`ALTER TRIGGER` is a DDL statement. Oracle performs an implicit commit around DDL, so pending DML changes in the same session can be committed before the trigger alteration. A later `ROLLBACK` cannot undo changes that were already committed. For that reason, trigger enable/disable management is kept in `07_trigger_management.sql`, separate from `06_go_live_test.sql`, which uses a single test transaction and finishes with `ROLLBACK`.

## 6. Question 3 – Should registrar_pkg keep checks that triggers now enforce?

The procedure-level checks can remain as an early validation layer. They can provide a clear application-facing message before attempting DML, while the database triggers remain the final protection for direct SQL changes that bypass the package. This is useful defense in depth, provided the same rules and error conditions are kept consistent in both places. The triggers are still necessary because package checks alone cannot protect data changed outside the package.

## 7. Go-Live differences between expected and actual results

The differences recorded in the report are explained by the starting data in this database:

- ENROLLMENTS contained 70 rows rather than the 75 assumed by the expected-results column.
- Of those rows, 66 had a non-NULL score, so G1 updated 66 rows rather than 71. The mismatch query returned 0 rows during G1.
- G17 recorded I = 1, U = 68, D = 0. The 68 updates consist of 66 from G1, one from the G7 student-status cascade, and one from G12.
- G18 returned the original state of 70 enrollments, 50 students, 35 seats for course 115, and 0 audit rows after rollback. The 70 enrollments correctly match the starting count in this database.
- G5 displayed the machine date recorded in the report: 2026-12-01.

These differences do not indicate a trigger failure; they reflect the actual starting row counts and date in the tested database. The report's supplied SQL Developer screenshot independently shows the original state as **70 / 50 / 35 / 0** and G1–G4 passing.

## 8. Lessons learned and challenges

This project demonstrates why validation that depends on other rows should not be placed in a row-level trigger on the same table. The mutating-table restriction makes trigger timing and level important design decisions. The `:OLD` and `:NEW` values are useful for recording changes, but the audit trigger must distinguish the DML operation being performed. The student-status cascade must be handled separately from ordinary enrollment validation. Statement-level capacity checking provides a safe point to evaluate the final result of a multi-row statement. The Go-Live tests also show why transaction control should remain outside triggers and why DDL-based trigger management must be run separately from a transaction intended to be rolled back.

## 9. Available SQL Developer test evidence

The attached SQL Developer output screenshot records:

- Original state: 70 enrollments, 50 students, 35 seats for course 115, and 0 audit rows.
- G1: 66 rows updated and 0 grade mismatches.
- G2: student values normalized to `Jane / Doe / jane.doe@email.com / Active`.
- G3: invalid email rejected with ORA-20101.
- G4: invalid status rejected with ORA-20101.

The screenshot is included in the PDF appendix. Other test outcomes are reported in the Go-Live results table and test summaries in the report.
