# Assignment 6: Guarding the Registrar Data — Triggers

**Author:** Izere Umwali Christa (ID: 28285)  
**Course:** INSY 8311  
**Branch:** `28285_izere_umwali_christa_assignment6`  
**Folder:** `Assignment6/`  
**Schema and Database:** `lecturer` on `XEPDB1`  

---

## Overview

In this assignment, I built database triggers and supporting PL/SQL logic to guard the registrar data in my `lecturer` schema on `XEPDB1`. Instead of relying only on application code to keep `STUDENTS`, `COURSES`, and `ENROLLMENTS` clean, the database itself now enforces rules **R1 through R11**, formats and normalizes student and score data, cascades student status changes, and records enrollment changes in `ENROLLMENT_AUDIT`.

Here is how my files in `Assignment6/` fit together:
* `01_setup_and_baseline.sql`: Checks or creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` and captures baseline counts before adding the triggers.
* `02_trg_support_pkg.sql`: Creates `TRG_SUPPORT_PKG` with error constants (`-20101` through `-20109`), formatted error raising, and the maintenance mode flag, and checks `REG_UTIL_PKG`.
* `03_validation_triggers.sql`: Creates the row-level validation triggers `TRG_STUDENTS_VALIDATE`, `TRG_ENROLLMENTS_BEFORE_INSERT`, `TRG_ENROLLMENTS_SCORE`, and `TRG_COURSES_PROTECT`.
* `04_audit_cascade_triggers.sql`: Creates `TRG_ENROLLMENTS_AUDIT`, `TRG_STUDENTS_STATUS_CASCADE`, `TRG_ENROLLMENTS_CAPACITY`, and `TRG_ENROLLMENTS_MAINTENANCE`.
* `05_report_pkg_audit.sql`: Adds `audit_report` to `REPORT_PKG` and runs a check on recent audit activity.
* `06_go_live_test.sql`: Runs go-live tests `G1` through `G18` in one transaction, rolls back test changes, and checks post-rollback counts.
* `07_trigger_management.sql`: Lists triggers, tests disabling and re-enabling `TRG_ENROLLMENTS_AUDIT`, verifies trigger and package statuses, and re-runs the baseline queries.

---

## How the Triggers Work Together

Each trigger focuses on a specific responsibility so rules do not clash or repeat unnecessary work:
* **Student data hygiene (`TRG_STUDENTS_VALIDATE`):** Fires `BEFORE INSERT OR UPDATE` at the row level on `STUDENTS` to trim and capitalize names, lowercase and validate emails, default or capitalize status, and reject invalid statuses or bad email formats using `trg_support_pkg.raise_error`.
* **Enrollment prerequisites and defaults (`TRG_ENROLLMENTS_BEFORE_INSERT`):** Fires `BEFORE INSERT` at the row level on `ENROLLMENTS` to default `enrollment_date` to `TRUNC(SYSDATE)` and `status` to `'Active'` when omitted, verify that the student is `'Active'`, and check that students enrolling in 500-level courses have a GPA of at least `3.0`.
* **Score rounding, letter grades, and grade protection (`TRG_ENROLLMENTS_SCORE`):** Fires `BEFORE INSERT OR UPDATE OF score, grade` at the row level on `ENROLLMENTS` to block direct edits to `grade` when `score` is not updated, reject out-of-range scores outside `0..100`, clear `grade` when `score` is `NULL`, or round scores with `reg_util_pkg.round_score` and assign grades with `reg_util_pkg.letter_grade`.
* **Course protection (`TRG_COURSES_PROTECT`):** Fires `BEFORE DELETE OR UPDATE OF max_students` at the row level on `COURSES` to block deleting courses that already have enrollments and block lowering `max_students` below current `'Active'` enrollments.
* **Maintenance mode gate (`TRG_ENROLLMENTS_MAINTENANCE`):** Fires `BEFORE INSERT OR UPDATE OR DELETE` at the statement level on `ENROLLMENTS` to block enrollment changes immediately when `trg_support_pkg.is_maintenance_mode` is `TRUE`.
* **Student status cascade (`TRG_STUDENTS_STATUS_CASCADE`):** Fires `AFTER UPDATE OF status` at the row level on `STUDENTS` (with a `WHEN` clause for leaving `'Active'`) to update that student's `'Active'` enrollments to `'Dropped'` and print how many rows changed.
* **Course capacity check (`TRG_ENROLLMENTS_CAPACITY`):** Fires `AFTER INSERT OR UPDATE OF status` at the statement level on `ENROLLMENTS` to query active enrollment counts per course with `GROUP BY` and `HAVING` and raise an error if any course exceeds `max_students`.
* **Audit trail (`TRG_ENROLLMENTS_AUDIT`):** Fires `AFTER INSERT OR UPDATE OR DELETE` at the row level on `ENROLLMENTS` to log `'I'`, `'U'`, and `'D'` changes along with `:OLD` and `:NEW` values into `ENROLLMENT_AUDIT`.

---

## Order of Trigger Execution for an `INSERT` on `ENROLLMENTS`

When an `INSERT` runs on `ENROLLMENTS`, Oracle executes the triggers in timing and level order:
1. **`BEFORE` statement-level trigger (`TRG_ENROLLMENTS_MAINTENANCE`):** Checks whether maintenance mode is turned on before any row is touched; if it is on, the statement stops right away.
2. **`BEFORE` row-level triggers on `ENROLLMENTS` (`TRG_ENROLLMENTS_BEFORE_INSERT` and `TRG_ENROLLMENTS_SCORE`):** For each row being inserted, defaults missing date or status, checks that the student is `'Active'` and meets the 500-level GPA requirement, checks score range or `NULL`, rounds the score, and sets the letter grade.
3. **`AFTER` row-level trigger on `ENROLLMENTS` (`TRG_ENROLLMENTS_AUDIT`):** After the row change is applied in the statement, records the `'I'` audit entry with the resulting `:NEW` status, score, and grade in `ENROLLMENT_AUDIT`.
4. **`AFTER` statement-level trigger on `ENROLLMENTS` (`TRG_ENROLLMENTS_CAPACITY`):** Once all rows in the statement have been processed, checks whether any course now has more `'Active'` enrollments than `max_students` and raises an error if a course is over capacity.

---

## Design Decisions

* **Centralized error handling in `TRG_SUPPORT_PKG`:** Putting the error constants (`-20101` through `-20109`) and `raise_error` in one package keeps error codes and messages consistent across all triggers instead of repeating hardcoded numbers and strings everywhere.
* **Statement-level triggers for aggregate capacity checks (`TRG_ENROLLMENTS_CAPACITY`):** Checking active counts per course after the statement finishes avoids mutating-table errors on `ENROLLMENTS` and handles multi-row inserts accurately.
* **No `COMMIT` or `ROLLBACK` inside triggers:** Leaving transaction control to the caller or test script lets a full test run or DML statement succeed or roll back as a single unit.

---

## Lessons Learned and Challenges Faced

* **Avoiding mutating-table errors (`ORA-04091`):** Querying `ENROLLMENTS` inside a row-level trigger on `ENROLLMENTS` during row changes causes a mutating-table error, which taught me to separate single-row checks from multi-row aggregate checks.
* **Running scripts and reading results in SQL Developer:** Running multi-statement scripts creates separate result tabs alongside script output, and split editor panes can happen if tabs get dragged into separate groups; checking each result tab carefully made it easier to match every query output to its step.
* **Keeping test data clean with `ROLLBACK`:** Wrapping go-live tests (`G1` through `G18`) and trigger-disable tests in a transaction and rolling back at the end let me verify changes and error handling without leaving test rows behind in `lecturer`.

---

## README Questions (Phases 3 and 5)

### README Question 1 (Phase 3.4): Why statement-level timing fits Rule R10 (`TRG_ENROLLMENTS_MAINTENANCE`)

Rule R10 is about whether `ENROLLMENTS` is in maintenance mode for the DML operation as a whole, not about inspecting or modifying individual row columns. Putting `TRG_ENROLLMENTS_MAINTENANCE` at the `BEFORE` statement level means Oracle checks `trg_support_pkg.is_maintenance_mode` once at the start of the statement and blocks disallowed `INSERT`, `UPDATE`, or `DELETE` statements upfront before row changes or row-level triggers run.

### README Question 2 (Phase 3.3): Capacity check in `TRG_ENROLLMENTS_BEFORE_INSERT` vs. `TRG_ENROLLMENTS_CAPACITY`

If a capacity check queries `ENROLLMENTS` inside a row-level trigger on `ENROLLMENTS` (`TRG_ENROLLMENTS_BEFORE_INSERT`), Oracle raises `ORA-04091` (mutating table) during row-level execution, especially on multi-row `INSERT ... SELECT` statements where rows are still being processed. Moving Rule R4 into `TRG_ENROLLMENTS_CAPACITY` (`AFTER INSERT OR UPDATE OF status` at the statement level) lets the check run after the rows are processed and query `GROUP BY` and `HAVING COUNT(*) > c.max_students` cleanly without `ORA-04091`.

### README Question 3 (Phase 5.2): Redundant checks in Assignment 5 `REGISTRAR_PKG` for Rules R3, R4, and R11

With the new triggers enforcing **R3** (student must be `'Active'`), **R4** (active enrollments in a course cannot exceed `max_students`), and **R11** (GPA at least `3.0` for 500-level courses), any matching checks inside my Assignment 5 `REGISTRAR_PKG` enrollment procedures for active student status, course seat availability, and 500-level GPA eligibility overlap with what the database triggers now guard.

* **Whether to keep or remove them:** I would **keep** those checks in `REGISTRAR_PKG` as a defense-in-depth layer rather than removing them. Keeping them lets package callers get early, clear validation feedback through `REGISTRAR_PKG`, while the triggers stay in place as the database-level safety net if someone runs direct SQL outside the package.

---

## Summary of My Verified Results

* **Phase 0 baseline (`01_setup_and_baseline.sql`):** 13 grade mismatch rows, 0 capacity overflow rows, and 0 student formatting issue rows.
* **Phase 1 package check (`02_trg_support_pkg.sql`):** `TRG_SUPPORT_PKG` spec and body compiled; error test 1 raised `ORA-20103` (`Course is full: CS202 has 25 of 25 seats taken`), error test 2 raised `ORA-20109` (`GPA is below 3.0 required for 500-level courses: Student GPA 2.40 < 3.00 for CS501`), and `REG_UTIL_PKG` returned `round_score(87.3)=87.5` and `letter_grade(87.5)=B`.
* **Phase 2 validation triggers (`03_validation_triggers.sql`):** `TRG_STUDENTS_VALIDATE`, `TRG_ENROLLMENTS_BEFORE_INSERT`, `TRG_ENROLLMENTS_SCORE`, and `TRG_COURSES_PROTECT` compiled cleanly.
* **Phase 3 audit and cascade triggers (`04_audit_cascade_triggers.sql`):** `TRG_ENROLLMENTS_AUDIT`, `TRG_STUDENTS_STATUS_CASCADE`, `TRG_ENROLLMENTS_CAPACITY`, and `TRG_ENROLLMENTS_MAINTENANCE` compiled cleanly.
* **Phase 4 audit report (`05_report_pkg_audit.sql`):** `REPORT_PKG` spec and body compiled, and `report_pkg.audit_report` returned `Summary -> Inserts: 0, Updates: 0, Deletes: 0` before DML changes.
* **Phase 5 go-live and trigger management (`06_go_live_test.sql` and `07_trigger_management.sql`):** After `ROLLBACK` in `G18`, counts returned to `ENROLLMENTS_COUNT = 71`, `STUDENTS_COUNT = 50`, `COURSES_COUNT = 15`, `COURSE_115_SEATS = 3`, and `AUDIT_ROWS_COUNT = 0`; disabling `TRG_ENROLLMENTS_AUDIT` during a test update on `enrollment_id = 1` logged `0` audit rows before rollback and re-enable; all 8 triggers are `ENABLED` and `VALID`; all 4 packages (`REGISTRAR_PKG`, `REG_UTIL_PKG`, `REPORT_PKG`, `TRG_SUPPORT_PKG`) are `VALID`; and re-running the baseline queries matched the initial counts of 13 grade mismatches, 0 capacity overflows, and 0 formatting issues.