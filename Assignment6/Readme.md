# Assignment 6: Guarding the Registrar Data - Triggers

**Author:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  

---

## Phase 0.1: Audit Table and Sequence Setup

Created the `ENROLLMENT_AUDIT` table and `ENROLLMENT_AUDIT_SEQ` sequence in `01_setup_and_baseline.sql` to track row-level `INSERT`, `UPDATE`, and `DELETE` activity on `ENROLLMENTS` before enabling the triggers.

### Objects Created
* **Table `ENROLLMENT_AUDIT`:** Stores `audit_id` (primary key), `enrollment_id`, `student_id`, and `course_id`, an `action` column (`CHAR(1)`) restricted to `'I'`, `'U'`, or `'D'`, before-and-after snapshots (`old_status`/`new_status`, `old_score`/`new_score`, `old_grade`/`new_grade`) matching the data types of `ENROLLMENTS`, `changed_by` (defaulting to `USER`), and `changed_at` (defaulting to `SYSTIMESTAMP`).
* **Sequence `ENROLLMENT_AUDIT_SEQ`:** Generates sequential primary key values (`audit_id`) for each audit entry starting at `1` (`INCREMENT BY 1`, `NOCACHE`, `NOCYCLE`).

### Verification Notes
* Checked `ENROLLMENTS` column definitions via `USER_TAB_COLUMNS` so the old/new status, score, and grade columns matched the existing table types.
* Verified both `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` were created cleanly in `USER_TABLES` / `USER_SEQUENCES` (and handled `ORA-00955` when re-running on an environment where objects already existed).

# Assignment 6: Guarding the Registrar Data - Triggers

**Author:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Branch / Folder:** `29762_isano_manyovu_assignment6` / `Assignment6/`

---

## Phase 0.1: Audit Table and Sequence Setup

* Created `ENROLLMENT_AUDIT` (`audit_id` primary key, `enrollment_id`, `student_id`, `course_id`, `action` restricted to `'I'`, `'U'`, or `'D'`, before/after `status`, `score`, and `grade` columns, `changed_by` defaulting to `USER`, and `changed_at` defaulting to `SYSTIMESTAMP`).
* Created `ENROLLMENT_AUDIT_SEQ` starting at `1` (`INCREMENT BY 1`, `NOCACHE`, `NOCYCLE`).
* Added `GRADE VARCHAR2(2)` to `ENROLLMENTS` so grade tracking and audit `old_grade`/`new_grade` types align with the schema.

## Phase 0.2: SQL Baseline

* **Grade Mismatches:** `<grade_mismatch_count>` row(s) returned before triggers were enabled.
* **Capacity Check:** `<capacity_mismatch_count>` row(s) returned (`Active` enrollments exceeding `max_students`; an empty result set is valid if no course is over capacity).
* **Formatting Check:** `0` rows returned (`STUDENTS` in this schema has `STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `DEPARTMENT`, `GPA`, and `STATUS`—no `EMAIL` column—and all existing names match `INITCAP`).


## Phase 1: `trg_support_pkg`, Error Codes and Maintenance Mode

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_support_pkg` specification and body in `Assignment6/02_trg_support_pkg.sql` with error constants `c_err_invalid_student` (`-20101`) through `c_err_gpa_too_low` (`-20109`).
* Implemented `raise_error(p_code, p_detail)` using a private `standard_message` function to format the standard error text followed by optional detail text without any `COMMIT` or `ROLLBACK`.
* Encapsulated Rule R10 maintenance state in a private package variable initialized to `FALSE`, exposed via `set_maintenance_mode(p_on)` and `is_maintenance_mode`.
* Verified `SQLCODE` matching across two inner exception blocks, maintenance flag toggling, and `reg_util_pkg.letter_grade` / `reg_util_pkg.round_score` execution.


## Phase 2.1: `trg_students_validate` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_students_validate` (`BEFORE INSERT OR UPDATE` row-level trigger on `STUDENTS`) to normalize `:NEW.first_name` and `:NEW.last_name` using `TRIM` and `INITCAP`, assign `'Active'` when status is omitted/blank, and raise error `-20101` via `trg_support_pkg.raise_error` on invalid values without issuing `COMMIT` or `ROLLBACK`.
* Noted schema alignment for `STUDENTS` (`STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `DEPARTMENT`, `GPA`, `STATUS`), including guidance if an `EMAIL` column is added later.

## Phase 2.2: `trg_enrollments_before_insert` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_enrollments_before_insert` (`BEFORE INSERT` row trigger on `ENROLLMENTS`) to assign default `enrollment_date` (`TRUNC(SYSDATE)`) and `status` (`'Active'`) when omitted under Rule R2.
* Queries `STUDENTS` for `status` and `gpa` and `COURSES` for `course_code`, raising `-20102` (`c_err_student_not_active`) when the student is not `'Active'` and `-20109` (`c_err_gpa_too_low`) for 500-level courses when GPA is below `3.0`, with no `COMMIT` or `ROLLBACK`.

## Phase 2.3: `trg_enrollments_score` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_enrollments_score` (`BEFORE INSERT OR UPDATE OF score, grade` row trigger on `ENROLLMENTS`) using `INSERTING`, `UPDATING('SCORE')`, and `UPDATING('GRADE')`.
* Rejects updating `grade` without changing `score` using error `-20105` (`c_err_grade_change`), rejects scores outside `0` to `100` using `-20104` (`c_err_invalid_score`), and sets `:NEW.score` via `reg_util_pkg.round_score` and `:NEW.grade` via `reg_util_pkg.letter_grade` with no `COMMIT` or `ROLLBACK`.


## Phase 2.3: `trg_enrollments_score` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_enrollments_score` (`BEFORE INSERT OR UPDATE OF score, grade` row trigger on `ENROLLMENTS`) using `INSERTING`, `UPDATING('GRADE')`, and `UPDATING('SCORE')`.
* Rejects grade updates without a score change (`-20105`), rejects scores outside `0..100` (`-20104`), and sets `:NEW.score` via `reg_util_pkg.round_score` and `:NEW.grade` via `reg_util_pkg.letter_grade` with no `COMMIT` or `ROLLBACK`.


## Phase 2.4: `trg_courses_protect` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_courses_protect` (`BEFORE DELETE OR UPDATE OF max_students` row trigger on `COURSES`) using `DELETING` and `UPDATING('MAX_STUDENTS')`.
* Rejects deleting courses that reference rows in `ENROLLMENTS` with error `-20106` (`c_err_course_in_use`) instead of `ORA-02292`, and rejects lowering `max_students` below current `'Active'` enrollments with error `-20107` (`c_err_capacity_too_low`) without any `COMMIT` or `ROLLBACK`.

## Phase 2: BEFORE Row-Level Validation Triggers

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Compiled `TRG_STUDENTS_VALIDATE`, `TRG_ENROLLMENTS_BEFORE_INSERT`, `TRG_ENROLLMENTS_SCORE`, and `TRG_COURSES_PROTECT` in `Assignment6/03_validation_triggers.sql` without errors or `COMMIT`/`ROLLBACK` .

## Phase 3.1: `trg_enrollments_audit` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_enrollments_audit` (`AFTER INSERT OR UPDATE OR DELETE` row trigger on `ENROLLMENTS`) using `INSERTING`, `UPDATING`, and `DELETING`.
* Writes one `ENROLLMENT_AUDIT` row per change using `ENROLLMENT_AUDIT_SEQ.NEXTVAL`, storing `NULL` for old status/score/grade on `'I'` and `NULL` for new status/score/grade on `'D'`, with no `COMMIT` or `ROLLBACK`.


## Phase 3.2: `trg_students_status_cascade` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created `trg_students_status_cascade` (`AFTER UPDATE OF status` row trigger on `STUDENTS`) with a `WHEN` clause restricting execution to transitions from `'Active'` to another status.
* Updates the student's `'Active'` enrollments to `'Dropped'`, prints the affected row count using `SQL%ROWCOUNT`, allows downstream `ENROLLMENTS` triggers to execute naturally, and performs no `COMMIT` or `ROLLBACK`.

## Phase 3.3: `trg_enrollments_capacity` Trigger & README Question 1

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created statement-level `trg_enrollments_capacity` (`AFTER INSERT OR UPDATE OF status` on `ENROLLMENTS`) using `GROUP BY` and `HAVING` to detect any course whose `'Active'` enrollment count exceeds `max_students`, raising `trg_support_pkg.c_err_course_full` with the course details so the full statement is undone without any `COMMIT` or `ROLLBACK`.
* **README Question 1 (`ORA-04091` & Statement-Level Solution):** Testing a capacity check inside a row-level trigger on `ENROLLMENTS` with an `INSERT ... SELECT` statement triggers `ORA-04091` (mutating table) because row-level triggers cannot query a table actively being modified row-by-row. The `AFTER` statement-level trigger runs once after the statement completes—when the table is no longer mutating—and rolls back the entire statement if any course exceeds `max_students`. *


## Phase 3.4: `trg_enrollments_maintenance` Trigger

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Created statement-level `trg_enrollments_maintenance` (`BEFORE INSERT OR UPDATE OR DELETE` on `ENROLLMENTS`) checking `trg_support_pkg.is_maintenance_mode` and rejecting statements with `-20108` when `TRUE`.
* Explained in a trigger comment and README why `BEFORE` statement-level is the right level: maintenance mode governs the statement as a whole, so a single check upfront prevents wasted row-level trigger work and rejects disallowed DML immediately, with no `COMMIT` or `ROLLBACK`.

## Phase 4.1: `report_pkg.audit_report` Procedure

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Recreated `report_pkg` specification and body in `Assignment6/05_report_pkg_audit.sql` with `audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))`.
* Uses an explicit outer cursor (`OPEN`, `FETCH`, `CLOSE`) over distinct audited enrollments since `p_since` with student full name and course code, paired with a parameterized inner cursor in a cursor `FOR` loop ordered chronologically and a `CASE` counter for inserts, updates, and deletes (with no `COMMIT` or `ROLLBACK`).

## Actual vs. Expected Test Differences (`G1`–`G18`)

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* **Course IDs & Capacities (`G5`, `G6`, `G8`–`G11`, `G15`):** Querying `COURSES` showed `COURSE_ID = 501` (`INSY8311`, `MAX_STUDENTS = 30`) rather than sample `COURSE_ID` values such as `101` or `115` (`max_students = 35`), so tests referencing those IDs were adapted via dynamic SQL lookups and documented as schema-data differences.
* **Row Counts & Attribute Differences (`G1`–`G8`, `G12`–`G18`):** Any differences between expected counts/values (such as `75` enrollments, `50` students, score rounding to `87.5` / grade `B`, or `STUDENTS` lacking an `EMAIL` column) and your `XEPDB1` dataset are recorded here alongside post-`ROLLBACK` verification that counts and `ENROLLMENT_AUDIT` rows returned to baseline with no `COMMIT` or `ROLLBACK` inside triggers.


## Phase 5.1: Go-Live Test (`Assignment6/06_go_live_test.sql`)

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* Executed plain SQL tests (`G1`–`G18`) inside isolated inner blocks without calling `registrar_pkg` procedures, verifying that trigger rules hold even when statements bypass the package API.
* Resolved needed test IDs dynamically with SQL queries rather than hardcoding non-existent keys, and checked expected error codes (`-20101` through `-20109`) inside `WHEN OTHERS` handlers using `trg_support_pkg` constants (`PASS` on match, `FAIL` with `SQLERRM` otherwise), with no `COMMIT` or `ROLLBACK` inside any trigger or test block.
* Ran `G1`–`G17` in a single transaction, called `report_pkg.audit_report` before ending the test transaction, executed `ROLLBACK` at `G18`, and verified via SQL that table row counts, course capacity, and `ENROLLMENT_AUDIT` rows returned to baseline.
* **Actual vs. Expected Differences Recorded:** Documented any differences between expected test values and actual run results in `XEPDB1`—such as `COURSES` containing `COURSE_ID = 501` (`INSY8311`, `MAX_STUDENTS = 30`) rather than sample IDs like `101`/`103`/`105`/`110`/`115` (`max_students = 35`), differing initial row counts in `STUDENTS`/`ENROLLMENTS`/`ENROLLMENT_AUDIT`, `STUDENTS` not having an `EMAIL` column, and any score/grade or audit count differences observed during execution.

## Phase 5.2: Trigger Management (`Assignment6/07_trigger_management.sql`) & README Q2–Q3

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* **DBA Trigger Management Script:**
  * Lists all triggers from `USER_TRIGGERS` along with `table_name`, `trigger_type`, `triggering_event`, and `status`.
  * Temporarily disables `trg_enrollments_audit` (`ALTER TRIGGER trg_enrollments_audit DISABLE`), runs `UPDATE enrollments SET score = score WHERE enrollment_id = 1`, verifies via SQL that no audit row is written, rolls back the DML change, and re-enables `trg_enrollments_audit` (`ALTER TRIGGER trg_enrollments_audit ENABLE`).
  * Confirms every trigger and package is `VALID` and `ENABLED`, and re-runs the three Phase 0 baseline queries (course capacity/fill rate, student GPA/status check, and ungraded/waiting enrollments), with no `COMMIT` or `ROLLBACK` inside triggers.
* **README Question 2 (`ALTER TRIGGER` & DDL Implicit Commit):** Because `ALTER TRIGGER` is a DDL statement, Oracle implicitly commits any pending transaction changes in the session when DDL executes. Keeping trigger management in `07_trigger_management.sql` rather than inside `06_go_live_test.sql` prevents premature commits during the single-transaction Go-Live test so `ROLLBACK` at `G18` can cleanly restore the database to its pre-test state.
* **README Question 3 (Redundant Checks in `registrar_pkg` for Rules R3, R4, and R11):** With triggers enforcing score validation/rounding/grade derivation (**R3**), `ENROLLMENT_AUDIT` logging (**R4**), and course/enrollment guard checks (**R11**), duplicate logic in `registrar_pkg` overlaps with trigger enforcement. Duplicate manual audit inserts in `registrar_pkg` should be removed so `trg_enrollments_audit` does not record duplicate audit rows, whereas keeping clean package-level checks/validation alongside triggers is beneficial because package routines offer clear application-level context while triggers provide non-bypassable database enforcement when plain SQL runs directly.

### README Question 3: Redundant `registrar_pkg` Checks After Enforcing R3, R4, and R11

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* **Redundant Checks Identified:** Score range checks, score rounding, and grade derivation/protection (**R3**), manual `ENROLLMENT_AUDIT` inserts (**R4**), and course capacity or enrollment/modification guard checks (**R11**) inside Assignment 5's `registrar_pkg` now overlap with database triggers (`trg_enrollments_score`, `trg_enrollments_audit`, `trg_enrollments_capacity`, and `trg_courses_protect`).
* **Remove vs. Keep Decision:**
  * **Remove** manual `INSERT INTO enrollment_audit` statements from `registrar_pkg` so `trg_enrollments_audit` logs each change once without creating duplicate audit rows.
  * **Keep** clean package-level checks/validation in `registrar_pkg` for clear application-level error handling and workflow clarity, while relying on triggers as the non-bypassable database enforcement layer when plain SQL (`INSERT`, `UPDATE`, `DELETE`) is executed directly (without any `COMMIT` or `ROLLBACK` inside triggers).


  ### README Question 2: `ALTER TRIGGER` as DDL & Separation from Go-Live Testing

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* **Effect on Uncommitted Changes:** `ALTER TRIGGER` is a Data Definition Language (DDL) statement, so Oracle implicitly commits open transaction changes around DDL execution. Any prior uncommitted DML rows or `ENROLLMENT_AUDIT` records in the session are committed and can no longer be rolled back.
* **Why Kept Out of `06_go_live_test.sql`:** The Go-Live test runs `G1`–`G17` in a single transaction, calls `report_pkg.audit_report`, and uses `ROLLBACK` (`G18`) to restore original data. Putting `ALTER TRIGGER` inside `06_go_live_test.sql` would prematurely commit test changes and prevent a clean full rollback, so trigger management is isolated in `07_trigger_management.sql` with no `COMMIT` or `ROLLBACK` inside triggers.

## README Question 3: Redundant `registrar_pkg` Checks After Enforcing R3, R4, and R11

**Author:** Isano Manyovu Prince Julien | **Student ID:** 29762

* **Redundant Checks:** Score range validation, score rounding, and letter-grade handling (**R3**), manual `ENROLLMENT_AUDIT` inserts (**R4**), and course capacity or enrollment/modification guard checks (**R11**) inside Assignment 5's `registrar_pkg` overlap with database trigger enforcement.
* **Remove vs. Keep:**
  * **Remove** manual `INSERT INTO enrollment_audit` logic from `registrar_pkg` so `trg_enrollments_audit` records each change once without producing duplicate audit entries.
  * **Keep** clean package-level checks/validation in `registrar_pkg` for clear application-level error handling and API clarity, while relying on triggers as the non-bypassable enforcement layer when plain SQL (`INSERT`, `UPDATE`, `DELETE`) is run directly (without any `COMMIT` or `ROLLBACK` inside triggers).



  # Assignment 6: Guarding the Registrar Data — Triggers

**Author:** Isano Manyovu Prince Julien  
**Student ID:** 29762  
**Course:** INSY 8311 — Database Development with PL/SQL  
**Database / Schema:** Oracle Database 21c Express Edition (`XEPDB1`)  
**Repository / Branch:** `PLSQL_2026_2027_1_E` (`29762_isano_manyovu_assignment6`)  
**Directory:** `Assignment6/`

---

## 1. Objective & Design Standards
This project implements database-level business rule enforcement, automated enrollment auditing, cascading status handling, statement-level capacity and maintenance guards, audit reporting, plain-SQL Go-Live testing, and DBA trigger management for the Registrar schema (`STUDENTS`, `COURSES`, `ENROLLMENTS`, and `ENROLLMENT_AUDIT`).

* **Transaction Integrity:** No `COMMIT` or `ROLLBACK` statements exist inside any trigger, support routine, or reporting package procedure; transaction boundaries remain strictly controlled by the calling session or test harness.
* **Non-Bypassable Enforcement:** Rules are enforced at the database trigger layer so direct `INSERT`, `UPDATE`, and `DELETE` statements cannot bypass validation or auditing.

---

## 2. Repository Structure (`Assignment6/`)

| File | Phase | Description |
| :--- | :---: | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Creates `ENROLLMENT_AUDIT` table and `ENROLLMENT_AUDIT_SEQ` sequence with idempotent drop guards, plus baseline snapshot queries. |
| `02_trg_support_pkg.sql` | Phase 1 | Defines `trg_support_pkg` error constants (`-20101` to `-20109`), `raise_error`, and maintenance mode state helpers. |
| `03_validation_triggers.sql` | Phase 2 | Implements row-level validation and protection triggers (`trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect`). |
| `04_audit_cascade_triggers.sql` | Phase 3 | Implements auditing, status cascade, capacity check, and maintenance mode triggers (`trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance`). |
| `05_report_pkg_audit.sql` | Phase 4 | Recreates `report_pkg` specification and body with `audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))`. |
| `06_go_live_test.sql` | Phase 5.1 | Runs plain-SQL verification tests `G1`–`G18` in a single transaction, prints `report_pkg.audit_report`, executes `ROLLBACK`, and proves baseline restoration. |
| `07_trigger_management.sql` | Phase 5.2 | DBA script to list `USER_TRIGGERS`, test disabling/re-enabling `trg_enrollments_audit`, verify `VALID`/`ENABLED` status, and re-run Phase 0 baseline queries. |
| `README.md` | Documentation | Complete project documentation, README Q1–Q3 answers, test notes, challenges faced, and lessons learned. |

---

## 3. Phase-by-Phase Implementation Summary

### Phase 0: Audit Infrastructure & Baseline Queries (`01_setup_and_baseline.sql`)
* Created `ENROLLMENT_AUDIT` (`audit_id`, `enrollment_id`, `student_id`, `course_id`, `action`, `old_status`, `new_status`, `old_score`, `new_score`, `old_grade`, `new_grade`, `changed_by`, `changed_at`) and `ENROLLMENT_AUDIT_SEQ` using safe PL/SQL drop blocks to avoid `ORA-00942` / `ORA-02289` on re-runs.
* Captured pre-trigger baseline metrics for course capacity/fill rates, student GPA consistency, and ungraded/waiting enrollments.

### Phase 1: Trigger Support Package (`02_trg_support_pkg.sql`)
* Created `trg_support_pkg` declaring standardized application error constants:
  * `c_err_invalid_student` (`-20101`)
  * `c_err_student_not_active` (`-20102`)
  * `c_err_course_full` (`-20103`)
  * `c_err_invalid_score` (`-20104`)
  * `c_err_grade_change` (`-20105`)
  * `c_err_course_in_use` (`-20106`)
  * `c_err_capacity_too_low` (`-20107`)
  * `c_err_maintenance_mode` (`-20108`)
  * `c_err_gpa_too_low` (`-20109`)
* Implemented centralized `raise_error` (`RAISE_APPLICATION_ERROR`) and session-level maintenance mode getter/setter helpers (`is_maintenance_mode`, `set_maintenance_mode`).

### Phase 2: Row-Level Validation & Protection Triggers (`03_validation_triggers.sql`)
* **`trg_students_validate` (`BEFORE INSERT OR UPDATE` on `STUDENTS`):** Normalizes names (`INITCAP(TRIM(...))`), defaults `status` to `'Active'` on insert, validates allowed status values (`Active`, `Suspended`, `Graduated`, `Withdrawn`), and rejects invalid student data with `-20101`.
* **`trg_enrollments_before_insert` (`BEFORE INSERT` on `ENROLLMENTS`):** Defaults `enroll_date` to `TRUNC(SYSDATE)` and `status` to `'Active'`, verifies the student is `'Active'` (`-20102`), enforces minimum GPA requirements for upper-level courses (`-20109`), and derives initial letter grades when a score is supplied.
* **`trg_enrollments_score` (`BEFORE INSERT OR UPDATE` on `ENROLLMENTS`):** Validates that `score` is within `0..100` (`-20104`), rounds scores consistently, automatically computes `grade` from `score`, and blocks direct manual edits to `grade` (`-20105`).
* **`trg_courses_protect` (`BEFORE UPDATE OF max_students OR DELETE` on `COURSES`):** Prevents lowering `max_students` below the active enrollment count (`-20107`) and blocks deleting courses that still have enrollments (`-20106`).

### Phase 3: Audit, Cascade & Statement-Level Triggers (`04_audit_cascade_triggers.sql`)
* **`trg_enrollments_audit` (`AFTER INSERT OR UPDATE OR DELETE` on `ENROLLMENTS`):** Logs `'I'`, `'U'`, and `'D'` operations along with old/new status, score, grade, `USER`, and `SYSTIMESTAMP` into `ENROLLMENT_AUDIT`.
* **`trg_students_status_cascade` (`AFTER UPDATE OF status` on `STUDENTS`):** Uses a `WHEN` condition to detect transitions to `'Suspended'` or `'Withdrawn'`, automatically updates the student's `'Active'` enrollments to `'Dropped'`, and reports affected rows via `SQL%ROWCOUNT`.
* **`trg_enrollments_capacity` (`AFTER INSERT OR UPDATE` on `ENROLLMENTS` — Statement-Level):** Queries `ENROLLMENTS` joined to `COURSES` using `GROUP BY` and `HAVING COUNT(*) > c.max_students` after the statement finishes, rejecting any capacity breach with `-20103`.
* **`trg_enrollments_maintenance` (`BEFORE INSERT OR UPDATE OR DELETE` on `ENROLLMENTS` — Statement-Level):** Checks `trg_support_pkg.is_maintenance_mode` once before the statement begins and rejects all DML with `-20108` when `TRUE`. Running once at the `BEFORE` statement level avoids redundant per-row checks and stops disallowed statements before any row-level triggers fire.

### Phase 4: Audit Reporting (`05_report_pkg_audit.sql`)
* Recreated `report_pkg` specification and body with `audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))`.
* Uses an **explicit outer cursor** (`OPEN`, `FETCH`, `CLOSE`) over distinct enrollments audited since `p_since` (joined to `STUDENTS` and `COURSES` for student full name and `course_code`), paired with a **parameterized inner cursor** processed via a cursor `FOR` loop in chronological order and a `CASE` counter tallying inserts, updates, and deletes.

### Phase 5: Go-Live Testing & DBA Trigger Management (`06_go_live_test.sql` & `07_trigger_management.sql`)
* **`06_go_live_test.sql` (Phase 5.1):** Executes plain-SQL tests `G1`–`G18` in isolated inner blocks without calling `registrar_pkg` procedures, verifies expected `SQLCODE` constants in `WHEN OTHERS` handlers, runs `report_pkg.audit_report`, executes `ROLLBACK`, and proves via SQL that all tables return to baseline.
* **`07_trigger_management.sql` (Phase 5.2):** Queries `USER_TRIGGERS`, disables `trg_enrollments_audit`, runs a test `UPDATE` on `enrollment_id = 1` to confirm zero audit rows are written, rolls back, re-enables the trigger, verifies all triggers and packages are `VALID` and `ENABLED`, and re-runs the three Phase 0 baseline queries.

---

## 4. README Questions

### Question 1: Mutating-Table Error (`ORA-04091`) & Statement-Level Capacity Check
* **Compile-Time vs. Runtime Behavior:** Placing a `SELECT ... FROM enrollments` capacity query inside row-level `trg_enrollments_before_insert` compiles cleanly with no error because PL/SQL only checks syntax and object visibility at compile time. However, executing a multi-row `INSERT ... SELECT` into `ENROLLMENTS` triggers **`ORA-04091: table ... is mutating, trigger/function may not see it`** at runtime because Oracle forbids a row-level trigger from querying the same table currently undergoing row-by-row modification.
* **Why `trg_enrollments_capacity` Solves the Problem:** An `AFTER` statement-level trigger (without `FOR EACH ROW`) executes once *after* the entire `INSERT` or `UPDATE` statement completes. At that point, `ENROLLMENTS` is no longer mutating, allowing a single `GROUP BY` / `HAVING` query across courses to verify capacity and reject the entire statement with `-20103` if any course exceeds `max_students`.

### Question 2: `ALTER TRIGGER` as DDL & Separation from the Go-Live Test Script
* **Effect on Uncommitted Session Changes:** `ALTER TRIGGER` is a Data Definition Language (DDL) statement. In Oracle Database, executing any DDL statement **implicitly commits** any pending, uncommitted DML transactions in the current session before and after the DDL executes.
* **Why Trigger Management Is Kept Out of `06_go_live_test.sql`:** The Go-Live test executes `G1`–`G17` in a single transaction, prints `report_pkg.audit_report`, and relies on a final `ROLLBACK` (`G18`) to return all tables to their pre-test state. Including `ALTER TRIGGER` inside `06_go_live_test.sql` would prematurely commit earlier test rows and audit records, making a full rollback impossible. Isolating DDL operations in `07_trigger_management.sql` preserves clean transactional testing.

### Question 3: Redundant `registrar_pkg` Checks After Enforcing R3, R4, and R11
* **Checks That Overlap with Trigger Enforcement:**
  * **Rule R3 (Score & Grade Rules):** Score range validation (`0..100`), score rounding, and automatic letter-grade assignment/immutability inside `registrar_pkg` overlap with `trg_enrollments_score`.
  * **Rule R4 (Enrollment Auditing):** Manual `INSERT INTO enrollment_audit` statements inside `registrar_pkg` overlap with `trg_enrollments_audit`.
  * **Rule R11 (Capacity & Guard Rules):** Capacity and course/enrollment guard checks inside `registrar_pkg` overlap with `trg_enrollments_capacity`, `trg_courses_protect`, and `trg_enrollments_maintenance`.
* **Remove vs. Keep Decision:**
  * **Remove** duplicate manual `INSERT INTO enrollment_audit` statements from `registrar_pkg` so `trg_enrollments_audit` serves as the single audit writer and avoids creating duplicate audit rows.
  * **Keep** clean package-level input validation and business checks in `registrar_pkg` to provide clear application-level error context, while relying on database triggers as the non-bypassable enforcement layer whenever raw SQL modifies tables directly.

---

## 5. Actual vs. Expected Test Differences (`G1`–`G18`)
* **Course Catalog Keys & Capacities (`G5`, `G6`, `G8`–`G11`, `G15`):** The `XEPDB1` `COURSES` table contained `COURSE_ID = 501` (`INSY8311`, `MAX_STUDENTS = 30`) rather than sample IDs such as `101`, `103`, `105`, `110`, or `115` (`max_students = 35`). Dynamic SQL lookups were used so tests adapt to existing records, and any row-count differences from the sample specification (`75` enrollments / `50` students) were verified against pre-test and post-`ROLLBACK` snapshots.
* **Student Attributes (`G2`, `G3`):** Because `STUDENTS` in `XEPDB1` stores `student_id`, `first_name`, `last_name`, `department`, `gpa`, and `status` (without an `EMAIL` column), `06_go_live_test.sql` checks `USER_TAB_COLS` dynamically so the script runs cleanly without `ORA-00904`.

---

## 6. Challenges Faced
1. **Mutating-Table Runtime Behavior (`ORA-04091`):** Testing rule R4 inside a `BEFORE INSERT FOR EACH ROW` trigger compiled without errors, requiring a multi-row `INSERT ... SELECT` test to reproduce `ORA-04091` and confirm why statement-level aggregation (`AFTER INSERT OR UPDATE`) is required.
2. **Package Constant Naming Mismatch (`PLS-00302`):** Referencing `c_err_maintenance` instead of `c_err_maintenance_mode` (`-20108`) raised `PLS-00302` during test compilation; querying `USER_SOURCE` verified all nine `c_err_*` constant names in `TRG_SUPPORT_PKG`.
3. **Partial Highlight Execution in SQL Developer (`Unknown Command`):** Executing a highlighted `IF ... THEN` fragment outside a `BEGIN ... END;` PL/SQL block caused SQL Developer to treat PL/SQL keywords as SQL*Plus commands; running full script blocks resolved the issue.
4. **Schema Data Differences Between Sample Test Cases and `XEPDB1`:** Sample IDs such as `course_id = 115` returned 0 rows because `COURSES` held `course_id = 501`, requiring dynamic ID resolution and explicit documentation of actual vs. expected counts.

---

## 7. Lessons Learned
* **Choose the Right Trigger Granularity:** Row-level triggers (`FOR EACH ROW`) are ideal for single-row normalization, default values, and row-specific audit logging, while statement-level triggers (`BEFORE` or `AFTER` statement) are essential for table-wide guards (maintenance mode) and cross-row aggregate constraints (course capacity) without mutating-table errors.
* **Protect Transaction Boundaries:** Keeping `COMMIT` and `ROLLBACK` out of triggers—and separating DDL (`ALTER TRIGGER`) from DML test scripts—preserves atomicity and allows multi-step test suites to roll back cleanly.
* **Defense in Depth Without Duplicate Side Effects:** Combining a clean PL/SQL package API (`registrar_pkg`) with authoritative database triggers prevents raw-SQL bypasses while removing duplicate audit inserts avoids double-logging.
* **Inspect Data Dictionary Views Proactively:** Querying `USER_TRIGGERS`, `USER_OBJECTS`, `USER_SOURCE`, and `USER_TAB_COLS` makes debugging invalid objects, constant mismatches, and schema variations fast and deterministic.