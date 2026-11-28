# Assignment 6: Guarding the Registrar Data – Database Triggers

* **Student Name:** MUHIRE Daddy
* **Student ID:** 29637
* **Git Branch:** `29637_muhire_daddy_assignment6`
* **Database Environment:** Oracle Database (`XEPDB1` / `LECTURER` Schema)
* **Submission Deadline:** Sunday, December 3, 2026, 11:59 PM

---

## 1. Project Overview & Repository Structure

This project implements a comprehensive, defensive PL/SQL trigger and package architecture to enforce registrar business rules (`R1`–`R11`), prevent invalid state transitions, maintain a complete audit trail, and support administrative maintenance windows without modifying client application code.

| Script / File | Phase | Description | Rules Enforced |
| :--- | :--- | :--- | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Idempotent creation of `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ`, plus pre-trigger baseline health checks. | Baseline |
| `02_trg_support_pkg.sql` | Phase 1 | Centralized custom error constants (`-20101` to `-20109`), `raise_error` helper, and session maintenance mode state. | `R1`–`R11` |
| `03_validation_triggers.sql` | Phase 2 | Row-level `BEFORE` triggers for student normalization, enrollment eligibility, score/grade sync, and course protection. | `R1, R2, R3, R5, R6, R9, R11` |
| `04_audit_cascade_triggers.sql` | Phase 3 | Statement-level maintenance lock, row-level audit logging, status cascade (`WHEN` clause), and statement-level capacity guard. | `R4, R7, R8, R10` |
| `05_report_pkg_audit.sql` | Phase 4 | `REPORT_PKG.AUDIT_REPORT` utilizing explicit and parameterized cursors to summarize audit history. | `R7` |
| `06_go_live_test.sql` | Phase 5.1 | Automated 18-case (`G1`–`G18`) end-to-end verification suite with full transactional `ROLLBACK`. | `R1`–`R11` |
| `07_trigger_management.sql` | Phase 5.2 | Trigger enable/disable lifecycle testing, `USER_OBJECTS` validity audit, and post-test baseline re-verification. | `R1, R4, R5, R7` |

---

## 2. Business Rules & Custom Error Code Mapping

All domain violations route through `TRG_SUPPORT_PKG.RAISE_ERROR` to produce consistent, machine-readable `ORA-201xx` application errors:

| Error Code | Constant Name | Rule(s) | Trigger(s) | Condition Blocked |
| :--- | :--- | :--- | :--- | :--- |
| `-20101` | `c_err_invalid_student` | `R1` | `TRG_STUDENTS_VALIDATE` | Missing names, malformed email, or invalid student status. |
| `-20102` | `c_err_student_not_active` | `R3` | `TRG_ENROLLMENTS_BEFORE_INSERT` | Enrolling a student whose status is not `'Active'`. |
| `-20103` | `c_err_course_full` | `R4` | `TRG_ENROLLMENTS_CAPACITY` | Active enrollments exceeding `COURSES.MAX_CAPACITY`. |
| `-20104` | `c_err_invalid_score` | `R5` | `TRG_ENROLLMENTS_SCORE` | Score outside the valid `[0, 100]` range. |
| `-20105` | `c_err_grade_change` | `R6` | `TRG_ENROLLMENTS_SCORE` | Manual `GRADE` modification without updating `SCORE`. |
| `-20106` | `c_err_course_in_use` | `R9` | `TRG_COURSES_PROTECT` | Deleting a course that has existing enrollment records. |
| `-20107` | `c_err_capacity_too_low` | `R9` | `TRG_COURSES_PROTECT` | Lowering `MAX_CAPACITY` below current `'Active'` enrollment count. |
| `-20108` | `c_err_maintenance_mode` | `R10` | `TRG_ENROLLMENTS_MAINTENANCE` | Any `INSERT`, `UPDATE`, or `DELETE` on `ENROLLMENTS` during maintenance mode. |
| `-20109` | `c_err_gpa_too_low` | `R11` | `TRG_ENROLLMENTS_BEFORE_INSERT` | Enrolling in a `500`-level course with a GPA `< 3.0`. |

---

## 3. How the Triggers Work Together & Firing Order (`INSERT` on `ENROLLMENTS`)

The triggers are layered across **statement-level** and **row-level** timing points so that cheap global checks reject invalid operations first, row-level transformations normalize `:NEW` values before persistence, and post-DML triggers enforce aggregate invariants and logging.

When an `INSERT INTO enrollments (...)` statement executes, Oracle fires the triggers in the following deterministic order:

1. **`TRG_ENROLLMENTS_MAINTENANCE` (`BEFORE STATEMENT`) — Rule `R10`**
   * **Action:** Checks `TRG_SUPPORT_PKG.IS_MAINTENANCE_MODE` once for the entire SQL statement.
   * **Why First:** Prevents unnecessary row-by-row lookups or constraint evaluations when the registrar system is locked for maintenance (`-20108`).
2. **`TRG_ENROLLMENTS_BEFORE_INSERT` (`BEFORE EACH ROW`) — Rules `R2, R3, R11`**
   * **Action:** Defaults `ENROLLMENT_DATE` to `TRUNC(SYSDATE)` and `STATUS` to `'Active'` (`R2`), verifies the student exists and has `STATUS = 'Active'` (`R3`, `-20102`), and checks that `GPA >= 3.0` if the target course code is `500`-level or higher (`R11`, `-20109`).
   * **Note on Multiple `BEFORE EACH ROW` Triggers:** When multiple triggers share the exact same timing point (`BEFORE INSERT FOR EACH ROW` on `ENROLLMENTS`), Oracle fires them in an unspecified order unless `FOLLOWS` is declared. Because `TRG_ENROLLMENTS_BEFORE_INSERT` validates student/course prerequisites (`status`, `gpa`) and `TRG_ENROLLMENTS_SCORE` independently normalizes `:NEW.score` and `:NEW.grade`, their mutations are orthogonal and safe regardless of relative order.
3. **`TRG_ENROLLMENTS_SCORE` (`BEFORE EACH ROW`) — Rules `R5, R6`**
   * **Action:** If `SCORE` is `NULL`, forces `GRADE := NULL`. If `SCORE` is provided, validates `0 <= SCORE <= 100` (`-20104`), rounds to the nearest `0.5` via `REG_UTIL_PKG.ROUND_SCORE`, and derives `GRADE` via `REG_UTIL_PKG.LETTER_GRADE`.
4. **Native Table Constraints Check**
   * **Action:** Oracle enforces `PRIMARY KEY`, `FOREIGN KEY`, `NOT NULL`, and `CHECK` constraints on the finalized `:NEW` row.
5. **`TRG_ENROLLMENTS_AUDIT` (`AFTER EACH ROW`) — Rule `R7`**
   * **Action:** Captures the finalized `:NEW` values (post-rounding and post-defaulting) and inserts an `'I'` record into `ENROLLMENT_AUDIT` with `USER` and `SYSTIMESTAMP`.
6. **`TRG_ENROLLMENTS_CAPACITY` (`AFTER STATEMENT`) — Rule `R4`**
   * **Action:** Queries the committed-within-transaction state of `COURSES` joined with `ENROLLMENTS` to ensure no course has `COUNT(Active enrollments) > MAX_CAPACITY`. If any course overflows, raises `-20103` and rolls back the entire statement (including the audit row inserted in Step 5).

### Cross-Table Cascade Interaction (`STUDENTS` $\rightarrow$ `ENROLLMENTS`)
When `STUDENTS.STATUS` changes from `'Active'` to `'Inactive'`, `'Suspended'`, or `'Graduated'`, `TRG_STUDENTS_STATUS_CASCADE` (`AFTER UPDATE OF status ON students FOR EACH ROW WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')`) updates matching `'Active'` rows in `ENROLLMENTS` to `'Dropped'`. That nested `UPDATE` automatically fires `TRG_ENROLLMENTS_MAINTENANCE`, `TRG_ENROLLMENTS_AUDIT` (logging `'U'` from `'Active'` to `'Dropped'`), and `TRG_ENROLLMENTS_CAPACITY` (freeing seats).

---

## 4. Design Decisions

* **Centralized Error & State Package (`TRG_SUPPORT_PKG`):** Defining error constants (`-20101` to `-20109`) and `g_maintenance_mode` in a package specification eliminates magic numbers across triggers, guarantees uniform error prefixes, and keeps maintenance mode scoped safely to the current database session.
* **Reuse of `REG_UTIL_PKG`:** Delegating score rounding and letter-grade calculation to `REG_UTIL_PKG` avoids duplicating grading thresholds (`A/B/C/D/F`) across triggers and batch packages.
* **Statement-Level Capacity Guard (`TRG_ENROLLMENTS_CAPACITY`):** Checking seat capacity in an `AFTER STATEMENT` trigger allows multi-row `INSERT` or `UPDATE` statements to evaluate aggregate seat counts cleanly after all rows in the statement have been processed, avoiding `ORA-04091` mutating-table errors.
* **`WHEN` Clause Filtering on Cascade Trigger:** Placing `(OLD.status = 'Active' AND NEW.status <> 'Active')` in the trigger header prevents PL/SQL context switches on student updates that do not transition a student out of `'Active'` status.
* **Atomic Audit Integrity:** Keeping `TRG_ENROLLMENTS_AUDIT` in the caller's transaction (rather than using `PRAGMA AUTONOMOUS_TRANSACTION`) ensures that if a later trigger (such as `TRG_ENROLLMENTS_CAPACITY`) or a `ROLLBACK` aborts the DML statement, no phantom audit records remain for changes that never occurred.

---

## 5. Required Phase 3 & Phase 5 Questions

### Question 1 (Phase 3): Mutating-Table Error (`ORA-04091`) Experiment & Resolution
* **What Happened:** When `TRG_ENROLLMENTS_BEFORE_INSERT` (`BEFORE EACH ROW` on `ENROLLMENTS`) was temporarily modified to query `SELECT COUNT(*) FROM enrollments WHERE course_id = :NEW.course_id` and tested with a multi-row `INSERT INTO enrollments SELECT ...`, Oracle immediately raised:
  ```text
  ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
  ```
* **Why It Happens:** During a row-level trigger execution, the target table (`ENROLLMENTS`) is actively mid-modification. Oracle blocks `SELECT` queries against the mutating table inside a row-level trigger because the table's intermediate state is inconsistent and read results would depend on arbitrary row processing order. (Single-row `INSERT ... VALUES` occasionally bypasses `ORA-04091` due to an internal Oracle optimization, which is why multi-row `INSERT ... SELECT` reliably exposes the flaw.)
* **How We Solved It:** Seat capacity enforcement (`R4`) was moved out of the row-level trigger into `TRG_ENROLLMENTS_CAPACITY`, an **`AFTER STATEMENT`** trigger on `ENROLLMENTS`. At the `AFTER STATEMENT` timing point, all row modifications for the statement are complete, the table is no longer mutating, and querying `ENROLLMENTS` to verify `COUNT(*) <= MAX_CAPACITY` succeeds cleanly for both single-row and bulk DML.

### Question 2 (Phase 5): Why `TRG_ENROLLMENTS_MAINTENANCE` Was Built at the `STATEMENT` Level
* **Performance & Fail-Fast Behavior:** Maintenance mode (`R10`) is a global, session-level gate independent of individual column values (`:NEW` or `:OLD`). Checking `TRG_SUPPORT_PKG.IS_MAINTENANCE_MODE` once in a `BEFORE STATEMENT` trigger rejects blocked DML immediately before Oracle processes any rows, avoids $N$ redundant PL/SQL invocations on bulk updates (such as updating 71 rows in `G1`), and still blocks 0-row statements during a maintenance window.

### Question 3 (Phase 5): Why `G1` (`UPDATE enrollments SET score = score`) Logged 71 Updates & Updated Grades
* **Row-Level `UPDATE` Semantics:** In Oracle, `UPDATE enrollments SET score = score WHERE score IS NOT NULL` still fires `BEFORE/AFTER UPDATE FOR EACH ROW` triggers for every row matching the `WHERE` clause (71 rows), even when the assigned value equals `:OLD.score`.
* **Automatic Data Remediation:** During `G1`, `TRG_ENROLLMENTS_SCORE` recalculated `GRADE := REG_UTIL_PKG.LETTER_GRADE(ROUND_SCORE(:NEW.score))` for all 71 rows. Consequently, the 12 rows identified in **Baseline 1** that previously had mismatched grades (e.g., `score = 88` stored with `grade = 'A'`) were automatically corrected to `'B'` during the update, and `TRG_ENROLLMENTS_AUDIT` recorded all 71 `'U'` events with exact `OLD` $\rightarrow$ `NEW` grade transitions.

---

## 6. Challenges Faced & Lessons Learned

1. **Schema Column Naming (`MAX_CAPACITY` vs. `max_students`):** Initial specifications referenced `max_students`, whereas the `LECTURER.COURSES` table defines `MAX_CAPACITY`. Verifying table metadata (`DESC courses`) early prevented compilation errors in `TRG_COURSES_PROTECT`, `TRG_ENROLLMENTS_CAPACITY`, and `06_go_live_test.sql`.
2. **Non-Identity Primary Keys in Test Inserts:** `STUDENTS.STUDENT_ID` and `ENROLLMENTS.ENROLLMENT_ID` do not auto-generate IDs via sequences or `IDENTITY` clauses in the base schema. Supplying explicit `NVL(MAX(id), 0) + 1` keys in `06_go_live_test.sql` resolved `ORA-01400` during `G2`, `G5`, and `G10`.
3. **Baseline 1 Persistence After `ROLLBACK`:** Because `G18` executes a full `ROLLBACK` at the end of `06_go_live_test.sql` to preserve the clean lab state, re-running Baseline 1 in `07_trigger_management.sql` still displays the original 12 un-remediated rows—confirming both that `G1` remediated them in-transaction and that `G18` cleanly restored the database.
```

You can now copy this into your local `README.md`, export your final PDF report with your terminal/SQL Developer screenshots, and push everything to branch `29637_muhire_daddy_assignment6`. Let me know if you need any final adjustments!