# Guarding the Registrar Data - PL/SQL Triggers

**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment 6 (Project):** Guarding the Registrar Data - Triggers  
**Student Name:** Dufitimana Arsene Johnkelly  
**Student ID:** 20251SEN009  
**Branch:** `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment6`  

---

## 1. Project Structure and Execution Order

All scripts are stored in `Assignment6/` and run sequentially without error in Oracle `XEPDB1` (`lecturer` schema):

1. `01_setup_and_baseline.sql` - Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` (idempotently if missing) and runs the three Phase 0 SQL baseline queries before any triggers are installed.
2. `02_trg_support_pkg.sql` - Creates `trg_support_pkg` (error-code constants `-20101` to `-20109`, `raise_error`, `set_maintenance_mode`, `is_maintenance_mode`) and verifies error codes alongside Assignment 5's `reg_util_pkg`.
3. `03_validation_triggers.sql` - Creates the four `BEFORE` row-level validation triggers: `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, and `trg_courses_protect`.
4. `04_audit_cascade_triggers.sql` - Creates the Phase 3 triggers: `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, and `trg_enrollments_maintenance`.
5. `05_report_pkg_audit.sql` - Re-creates `report_pkg` (preserving all Assignment 5 routines) and adds `report_pkg.audit_report(p_since)` using an explicit outer cursor and a parameterized inner cursor `FOR` loop.
6. `06_go_live_test.sql` - Executes the plain-SQL Go-Live test suite (`G1`–`G18`) in a single atomic transaction, runs `report_pkg.audit_report`, executes `ROLLBACK`, and verifies original table counts.
7. `07_trigger_management.sql` - Lists all 8 triggers from `USER_TRIGGERS`, tests disabling/enabling `trg_enrollments_audit` with `ROLLBACK`, checks `USER_OBJECTS` validity, and re-runs the three Phase 0 baseline queries.

---

## 2. Phase 0 SQL Baseline Results

Before creating any triggers, the three Phase 0 baseline queries returned:

| Baseline Query | Rows Returned | Observed Finding |
|---|---|---|
| 1. Grade mismatches (`CASE` vs. stored `grade`) | **13 rows** | Enrollments `2, 14, 16, 24, 31, 35, 43, 47, 53, 62, 68, 69, 73` had stale stored grades (e.g., Enrollment `16`, Henry Moore in `CS101`, had score `78.5` with stored grade `B` instead of `C`). |
| 2. Capacity check (`Active > max_students`) | **0 rows** | Empty result (`no rows selected`); no course currently exceeds its `max_students` seat limit. |
| 3. Formatting check (`LOWER` / `INITCAP`) | **0 rows** | Empty result (`no rows selected`); all 50 existing students already have lowercase emails and `INITCAP` first/last names. |

---

## 3. How the Triggers Work Together

The eight triggers protect `STUDENTS`, `COURSES`, and `ENROLLMENTS` regardless of whether changes arrive via `registrar_pkg` or direct SQL in SQL Developer:

- **Shared infrastructure (`trg_support_pkg`, `reg_constants_pkg`, `reg_util_pkg`):** All error numbers (`c_err_invalid_student` `-20101` through `c_err_gpa_too_low` `-20109`) and message formatting live in `trg_support_pkg.raise_error`, while score rounding (`round_score`), letter grading (`letter_grade`), and business constants (`c_student_active`, `c_enrollment_active`, `c_min_score`, `c_max_score`, `c_min_gpa_500level`, `c_high_level_digit`) are reused directly from Assignment 5. No trigger contains `COMMIT`, `ROLLBACK`, or hardcoded error literals.
- **Cross-table cascade (`STUDENTS` -> `ENROLLMENTS`):** Updating a student's `status` on `STUDENTS` first passes `trg_students_validate` (`BEFORE EACH ROW`, Rule R1), then fires `trg_students_status_cascade` (`AFTER EACH ROW` with `WHEN (OLD.status = 'Active' AND NVL(NEW.status, 'X') <> 'Active')`, Rule R8). Its `UPDATE enrollments SET status = 'Dropped'` automatically invokes the `ENROLLMENTS` triggers (`trg_enrollments_maintenance`, `trg_enrollments_audit`, and `trg_enrollments_capacity`), recording the cascade in `ENROLLMENT_AUDIT`.
- **Course protection (`COURSES`):** `trg_courses_protect` (`BEFORE DELETE OR UPDATE OF max_students`, Rule R9) reads `ENROLLMENTS` (a different table, so no mutating-table conflict occurs) to block deleting courses with any enrollments (`-20106`) or lowering `max_students` below current `Active` enrollments (`-20107`).

### Firing Order for an `INSERT` on `ENROLLMENTS`

When a plain `INSERT INTO enrollments ...` runs, Oracle fires the triggers in the following sequence:

1. **`trg_enrollments_maintenance` (`BEFORE STATEMENT`, Rule R10):** Fires once first. If `trg_support_pkg.is_maintenance_mode` is `TRUE`, it raises `-20108` immediately before any row is touched.
2. **Row-level validation (`BEFORE EACH ROW`):**
   - `trg_enrollments_before_insert` (Rules R2, R3, R11): Defaults missing `enrollment_id` (`enrollment_seq.NEXTVAL`), `enrollment_date` (`TRUNC(SYSDATE)`), and `status` (`'Active'`); checks that the student is `'Active'` (`-20102`) and that 500-level courses require `GPA >= 3.00` (`-20109`).
   - `trg_enrollments_score` (Rules R5, R6): Ensures a non-null `grade` is not supplied with a `NULL` score (`-20105`), validates `0 <= score <= 100` (`-20104`), rounds `score` via `reg_util_pkg.round_score`, and assigns `:NEW.grade` via `reg_util_pkg.letter_grade`.
   *(Because these two `BEFORE EACH ROW` triggers operate on independent columns/rules, their relative firing order does not affect correctness.)*
3. **Table constraints & row write:** Oracle checks PK, unique `(student_id, course_id)`, FK (`student_id`, `course_id`), and `CHECK` constraints, then inserts the row.
4. **`trg_enrollments_audit` (`AFTER EACH ROW`, Rule R7):** Inserts an `'I'` record into `ENROLLMENT_AUDIT` with `:NEW.status`, `:NEW.score`, `:NEW.grade`, `USER`, and `SYSTIMESTAMP`.
5. **`trg_enrollments_capacity` (`AFTER STATEMENT`, Rule R4):** Fires once after all rows of the statement are inserted. Queries `COURSES` joined to `ENROLLMENTS` (`GROUP BY` / `HAVING COUNT(*) > max_students`). If any course is over capacity, it calls `trg_support_pkg.raise_error(c_err_course_full, ...)`, causing Oracle to roll back the entire statement—undoing both the `ENROLLMENTS` row and its `ENROLLMENT_AUDIT` row.

---

## 4. Design Decisions

1. **Centralized error formatting (`trg_support_pkg.raise_error`):** All triggers pass a package constant and detail string to `raise_error`, ensuring uniform `ORA-2010x` messages and eliminating duplicate `RAISE_APPLICATION_ERROR` literals.
2. **Reusing Assignment 5 packages without duplication:** `trg_enrollments_score` calls `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade`, and triggers read status/score/GPA thresholds from `reg_constants_pkg` instead of duplicating formulas or magic numbers.
3. **Handling `NULL` values and deleted rows in `audit_report`:** In `report_pkg.audit_report`, the outer cursor queries `ENROLLMENT_AUDIT` directly (`LEFT JOIN courses`) rather than inner-joining `ENROLLMENTS`, so audit history remains printable even for deleted enrollments (`action = 'D'`).
4. **Defensive `maintenance_mode` cleanup in `06_go_live_test.sql`:** Test `G16` resets `trg_support_pkg.set_maintenance_mode(FALSE)` inside both the normal path and the `EXCEPTION` block so a failed test never leaves `ENROLLMENTS` locked for the rest of the session.

---

## 5. Answers to README Questions

### Question 1 (Phase 3.3): Mutating-Table Error (`ORA-04091`) in `trg_enrollments_before_insert`

When the Rule R4 capacity check (`SELECT COUNT(*) FROM enrollments WHERE course_id = :NEW.course_id AND status = 'Active'`) was placed inside `trg_enrollments_before_insert` (`FOR EACH ROW`) and tested using `INSERT INTO enrollments (...) SELECT ... FROM students WHERE student_id = 1010`, Oracle raised:

```text
ERROR at line 2:
ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_ENROLLMENTS_BEFORE_INSERT", line 5
ORA-04088: error during execution of trigger 'LECTURER.TRG_ENROLLMENTS_BEFORE_INSERT'
```

- **What this error means:** During a multi-row DML statement (such as `INSERT ... SELECT` or a multi-row `UPDATE`), `ENROLLMENTS` is actively changing row by row and is in an inconsistent ("mutating") state. Oracle forbids a row-level trigger from querying the same table it is defined on because the query result would depend on arbitrary row-processing order and read incomplete changes.
- **Why the statement-level trigger solves it:** `trg_enrollments_capacity` is an `AFTER INSERT OR UPDATE OF status` **statement-level** trigger. It runs once after all affected rows have been applied and `ENROLLMENTS` is no longer mutating. It safely checks all courses in one `GROUP BY ... HAVING` query; if any course exceeds `max_students`, raising `-20103` triggers Oracle's statement-level rollback, cleanly undoing the entire `INSERT` (verified in Test `G10`).

### Question 2 (Phase 5.2): Why `ALTER TRIGGER` Is Kept Out of `06_go_live_test.sql`

`ALTER TRIGGER ... DISABLE` and `ALTER TRIGGER ... ENABLE` are **DDL statements**. In Oracle, every DDL statement issues an **implicit `COMMIT` both before and after** execution. If `ALTER TRIGGER` were placed inside `06_go_live_test.sql`, it would immediately commit all preceding uncommitted test changes (`G1`–`G17`), making the final `ROLLBACK` in `G18` ineffective and permanently modifying `ENROLLMENTS`, `STUDENTS`, and `ENROLLMENT_AUDIT`. Keeping trigger management in `07_trigger_management.sql` preserves the single-transaction atomicity of the Go-Live test.

### Question 3 (Phase 5.2): Redundant Checks in Assignment 5's `registrar_pkg`

Now that triggers enforce Rules R3, R4, and R11 on `ENROLLMENTS` directly:

- Inside `registrar_pkg.can_enroll`, the following checks overlap with the new triggers:
  1. Student `'Active'` check (`c_student_active`) — now also enforced by `trg_enrollments_before_insert` (R3, `-20102`).
  2. Course seat capacity check (`reg_util_pkg.seats_left <= 0`) — now also enforced by `trg_enrollments_capacity` (R4, `-20103`).
  3. 500-level GPA `>= 3.00` check — now also enforced by `trg_enrollments_before_insert` (R11, `-20109`).
  *(Additionally, `record_score` overlaps with `trg_enrollments_score` on 0–100 validation, rounding, and grade derivation.)*
- **Keep or remove?** **Keep them in `registrar_pkg`.** `registrar_pkg.enroll_student` relies on `can_enroll` to return a friendly `OUT` status message (`'Rejected: COURSE FULL'`), log rejected requests into `REGISTRAR_LOG`, and increment session rejection counters **without throwing an unhandled exception** that would abort caller loops. Meanwhile, the triggers act as an unbypassable database-level safeguard whenever someone executes plain SQL directly against the tables.

---

## 6. Challenges Faced and Lessons Learned

1. **Distinguishing `UPDATE enrollments SET score = score` vs. `UPDATE enrollments SET grade = 'A'`:**  
   In `trg_enrollments_score`, Rule R6 must block changing `grade` directly (`G14`) while still allowing `UPDATE enrollments SET score = score` (`G1`) so stale grades get recomputed from existing scores. Using `IF UPDATING('GRADE') AND NOT UPDATING('SCORE')` cleanly separated those two cases.
2. **Statement-level atomicity with `AFTER EACH ROW` auditing:**  
   Because `trg_enrollments_audit` runs `AFTER EACH ROW` and `trg_enrollments_capacity` runs `AFTER STATEMENT`, an over-capacity insert writes a temporary audit row that Oracle automatically rolls back when `trg_enrollments_capacity` raises `-20103` (verified in `G10` and `G17`: `I = 1, U = 73, D = 0`).
3. **Formatting numbers cleanly in `audit_report`:**  
   Using `RTRIM(TO_CHAR(..., 'FM990.09'), '.')` avoided trailing decimal dots on integer scores while keeping `.5` increments clearly readable in the audit output.
