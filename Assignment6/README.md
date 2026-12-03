# PL/SQL Assignment 6: Guarding the Registrar Data — Triggers

**Author:** RWANGABWOBA IGIRANEZA MARIE PAUL  
**Student ID:** 28210  
**Branch:** 28210_Rwangabwoba_Igiraneza_Marie_Paul_assignment6  


## Overview
This project adds database-level enforcement via PL/SQL triggers, a shared support package (`trg_support_pkg`), and an audit reporting procedure (`report_pkg.audit_report`) so registrar rules hold even when statements are run directly against tables in SQL Developer.

## Scripts in `Assignment6/`
* `01_setup_and_baseline.sql`: Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` and runs the three Phase 0 baseline queries.
* `02_trg_support_pkg.sql`: Creates `trg_support_pkg` (error constants `-20101` to `-20109`, `raise_error`, `set_maintenance_mode`, `is_maintenance_mode`) and runs package/utility checks.
* `03_validation_triggers.sql`: Creates `BEFORE` row-level triggers `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, and `trg_courses_protect`.
* `04_audit_cascade_triggers.sql`: Creates `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, and `trg_enrollments_maintenance`.
* `05_report_pkg_audit.sql`: Re-creates `report_pkg` spec and body with `audit_report`.
* `06_go_live_test.sql`: Runs Go-Live tests `G1`–`G17` in one transaction, calls `report_pkg.audit_report`, executes `ROLLBACK`, and runs the `G18` state check.
* `07_trigger_management.sql`: Lists triggers from `USER_TRIGGERS`, tests disabling/re-enabling `trg_enrollments_audit` with a `ROLLBACK`, verifies `VALID` and `ENABLED` states, and re-runs the Phase 0 baseline queries.

## How the Triggers Work Together & `INSERT` Firing Order on `ENROLLMENTS`
Triggers centralize error raising through `trg_support_pkg.raise_error` and reuse `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade`. When an `INSERT` runs on `ENROLLMENTS`, triggers fire in this order:
1. `trg_enrollments_maintenance` (`BEFORE` statement, `R10`): Rejects changes with `-20108` if maintenance mode is enabled.
2. `trg_enrollments_before_insert` (`BEFORE` row, `R2`, `R3`, `R11`): Sets default `enrollment_date` (`TRUNC(SYSDATE)`) and `status` (`'Active'`), requires an `'Active'` student (`-20102`), and checks GPA `>= 3.0` for 500-level courses (`-20109`).
3. `trg_enrollments_score` (`BEFORE` row, `R5`, `R6`): Rejects scores outside `0..100` (`-20104`), rounds score to the nearest `0.5`, and sets `:NEW.grade` (or `NULL` when score is `NULL`).
4. `trg_enrollments_audit` (`AFTER` row, `R7`): Inserts an `'I'` record into `ENROLLMENT_AUDIT` with old/new values, user, and timestamp.
5. `trg_enrollments_capacity` (`AFTER` statement, `R4`): Checks active enrollment counts against `max_students` after the statement finishes and raises `-20103` if exceeded.

## Design Decisions, Lessons Learned & Challenges
* **Design decisions**: Maintenance state is private inside `trg_support_pkg` with controlled getter/setter subprograms; capacity validation runs at the statement level after row changes complete; status cascade uses a `WHEN` clause to fire only when leaving `'Active'`; and `06_go_live_test.sql` uses a single transaction ending in `ROLLBACK` so test data does not pollute the database.
* **Lessons learned**: Separating row-level and statement-level triggers prevents mutating-table errors (`ORA-04091`), and using `trg_support_pkg.raise_error` keeps error codes and messages consistent across all triggers.
* **Challenges**: Aligning test expectations with actual row counts and IDs in the `lecturer` schema and keeping `COMMIT`/`ROLLBACK` out of triggers and called procedures required careful verification during testing.

## Questions (Phases 3 & 5)
* **Question 1 (Phase 3.3 — `R4` capacity check in `trg_enrollments_before_insert` vs. `trg_enrollments_capacity`)**: Querying `ENROLLMENTS` inside a row-level trigger on `ENROLLMENTS` during a multi-row `INSERT ... SELECT` triggers `ORA-04091` (mutating table) because rows in the table are actively being modified and cannot be queried consistently per row. Using a statement-level `AFTER` trigger (`trg_enrollments_capacity`) runs once after all rows of the statement are processed, allowing a single `GROUP BY` / `HAVING` check against `max_students` and raising `-20103` to undo the statement cleanly.
* **Question 2 (Phase 5.2 — `ALTER TRIGGER` is DDL)**: Because `ALTER TRIGGER` is DDL, executing it triggers an implicit commit of any uncommitted changes in the session and cannot be rolled back. Keeping trigger management in `07_trigger_management.sql` rather than `06_go_live_test.sql` ensures `06_go_live_test.sql` can roll back all test changes cleanly for `G18`.
* **Question 3 (Phase 5.2 — Redundant checks in Assignment 5 `registrar_pkg`)**: Now that triggers enforce `R3` (active student), `R4` (course capacity), and `R11` (500-level GPA `>= 3.0`), duplicate checks in `registrar_pkg` overlap with database-level enforcement. Keeping clear pre-checks in `registrar_pkg` provides helpful caller-level feedback while the triggers act as the final database-wide guard against direct SQL changes.