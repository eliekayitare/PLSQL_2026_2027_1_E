# Assignment 6

- **Name:** Buregeya Teta Samuella
- **Student ID:** 28288
- **Group:** E


---

## 1. Overview

This module adds 8 triggers, 1 support package (`trg_support_pkg`), 1 audit table (`ENROLLMENT_AUDIT`) with its sequence (`ENROLLMENT_AUDIT_SEQ`) and an `audit_report` procedure within `report_pkg`. The triggers all operate at different points in time: the validation triggers will reject bad data prior to it being saved, the audit trigger will record every successful `INSERT`, `UPDATE` and `DELETE` on `ENROLLMENTS` into `ENROLLMENT_AUDIT` (which is read by `report_pkg.audit_report`), the cascade trigger will set a student's active enrollments to `Dropped` when the student is no longer active and the capacity and maintenance triggers will protect the statement. Six of the eight triggers call on `trg_support_pkg` for the shared error codes, error messages and the maintenance mode flag. The two that don't are `trg_enrollments_audit` and `trg_students_status_cascade`.

---

## 2. Phase 0 Baseline Row Counts

Before creating any triggers, three baseline queries were run on the existing tables:

- **Grade mismatches:** 13 rows (existing enrolments where the stored grade did not match the numeric score).
- **Capacity check:** 0 rows (i.e. no courses had more `Active` enrolments than `max_students`).
- **Formatting check:** 0 rows (no students had uncapitalised names or uppercase letters in their email).

An empty result (0 rows) is a perfectly valid answer as it indicates that the data in question has already passed the capacity and formatting checks. When the same three queries were run again (again refer to Figure 25 in the report) after all the triggers had been created, they returned the identical results (13, 0 and 0) as before because all the Go-Live test changes had been rolled back at the end of Phase 5.1.

---

## 3. Firing Order for an INSERT on ENROLLMENTS

When a new row is inserted into `ENROLLMENTS`, Oracle runs the triggers in five steps:

1. **BEFORE statement (`trg_enrollments_maintenance`):** checks `trg_support_pkg.is_maintenance_mode` and will block the `INSERT` with `-20108` if maintenance mode is on.
2. **BEFORE row (`trg_enrollments_before_insert` and `trg_enrollments_score`):** sets default `enrollment_date` and `status`, blocks non-active students (`-20102`) and low GPA 500 level enrollments (`-20109`), rounds any score and sets the letter grade (`-20104`, `-20105`).
3. **Row insertion:** Oracle writes the new row into `ENROLLMENTS`.
4. **AFTER row (`trg_enrollments_audit`):** Insert an `'I'` row into `ENROLLMENT_AUDIT` using `ENROLLMENT_AUDIT_SEQ.NEXTVAL` with the new status, score and grade.
5. **AFTER statement (`trg_enrollments_capacity`):** counts active enrolments per course after the statement has finished and raises `-20103` to undo the insert if any course goes over `max_students`.

**Notes on trigger execution:**

- Oracle doesn't guarantee the order between `trg_enrollments_before_insert` and `trg_enrollments_score` as both of those triggers fire at the `BEFORE` row level and neither one makes use of `FOLLOWS` or `PRECEDES`.
- `trg_students_status_cascade` doesn't fire on an `INSERT` into `ENROLLMENTS`. It only fires on an `UPDATE OF status` on `STUDENTS`.

---

## 4. Design Decisions

- **Error constants and `raise_error` in `trg_support_pkg`:** All the custom error numbers (`-20101` to `-20109`) are defined as constants and are all raised via a single `raise_error` procedure. So every trigger uses the same error codes and the same message format.
- **Private maintenance flag (`g_maintenance`):** declared in the `trg_support_pkg` body, accessed only via `set_maintenance_mode` and `is_maintenance_mode` so outside code cannot change it directly.
- **Statement level capacity trigger (`trg_enrollments_capacity`):** Written as an `AFTER` statement trigger rather than a row level trigger so that it can query `ENROLLMENTS` without getting the `ORA-04091` and can still deal with multi-row inserts.
- **Statement level maintenance trigger (`trg_enrollments_maintenance`):** Written as a `BEFORE` statement trigger as maintenance mode applies to the whole statement and we want to stop it once before any row is even touched.
- **Literal `'Active'` in the `trg_students_status_cascade` `WHEN` clause:** we used `'Active'` literally in the `WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')` because Oracle won't allow package constants in a trigger `WHEN` clause.
- **`MAX()` in single row lookups:** we used `SELECT MAX(...) INTO ...` in `trg_enrollments_before_insert` so that if you query a missing `student_id` or `course_id` you get `NULL` rather than getting `NO_DATA_FOUND`.
- **No `COMMIT` or `ROLLBACK` within the triggers:** the triggers themselves do not `COMMIT` or `ROLLBACK` so they remain within the caller's transaction and a complete test run can be rolled back with a single `ROLLBACK`.
- **Reusing the Assignment 5 packages:** re-used `reg_util_pkg` (`round_score`, `letter_grade`) and `reg_constants_pkg` (status values, score limits, 500 level GPA threshold) so the business rules are all in one place.

---

## 5. Q1: Mutating Table Error (`ORA-04091`)

In Phase 3 (Figs 10 & 11 in the report) we created a temporary `BEFORE INSERT ... FOR EACH ROW` trigger (`TRG_Q1_CAPACITY_TRY`) on `ENROLLMENTS` to count the number of active enrolments in the row level trigger body. When we ran a multi-row `INSERT ... SELECT` on `ENROLLMENTS` we got an `ORA-04091` error at line 5 (the `SELECT COUNT(*) FROM ENROLLMENTS`) with the message "table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it".

This is because `ENROLLMENTS` is in the middle of being modified whilst a row level trigger is running and Oracle therefore prevents the trigger from querying that very same table whilst its rows are still being changed. The issue is resolved by making `trg_enrollments_capacity` an `AFTER INSERT OR UPDATE OF status` statement level trigger as it only fires after the whole statement has finished changing all the rows and `ENROLLMENTS` is no longer mutating and can be safely queried.

---

## 6. Q2: Why Trigger Management Is Kept Out of the Go-Live Script

`ALTER TRIGGER` is a DDL statement and Oracle does an implicit `COMMIT` before and after any DDL. The Go-live script (`06_go_live_test.sql`) runs all of the `G1` to `G17` in one transaction and finishes with a `ROLLBACK` so that `G18` can prove the data is back to where it was originally. If an `ALTER TRIGGER` were in that script then Oracle would commit the test changes at that point and the final `ROLLBACK` would not be able to undo them and the proof would fail.

---

## 7. Q3: Redundant Checks in `registrar_pkg`

With the new triggers active on `ENROLLMENTS`, three checks inside `registrar_pkg` are now duplicated at the table level:

- **R3 (Active student check):** `trg_enrollments_before_insert` now checks that the student is `Active` (`-20102`).
- **R4 (Course capacity check):** `trg_enrollments_capacity` now checks that active enrolments don't exceed `max_students` (`-20103`).
- **R11 (500 level minimum GPA check):** `trg_enrollments_before_insert` now checks that the student meets `c_min_gpa_advanced` for 500 level courses (`-20109`).

**Decision: Keep them in `registrar_pkg`.** I'd keep the checks in `registrar_pkg` rather than removing them. If the caller is using `registrar_pkg.enroll_student` then having the checks in the package allows the procedure to deal with the rejections in a clean manner (write an `ENROLL_REJECTED` to `REGISTRAR_LOG`, increment the session rejection counter and return a suitable message) rather than failing with an unhandled trigger exception (`ORA-20102`, `ORA-20103` or `ORA-20109`). The triggers will still protect the database if someone does a direct `INSERT` or `UPDATE`.

---

## 8. Lessons Learned and Challenges

- **Error stack lines in the test output:** I saw a number of `ORA-06512` and `ORA-04088` lines in the Go-live test output and had to work out that those were just the error stack from `SQLERRM`. The `SQLCODE` checked out and confirmed that the expected custom error was being raised.
- **Testing without changing the data:** as the triggers can't `COMMIT` or `ROLLBACK` then the entire Go-Live script (`G1` to `G17`) runs in a single transaction so a single `ROLLBACK` at the end will undo everything. We then added a separate `G18` check after the `ROLLBACK` to prove that the data was back to its original state.
- **Choosing `BEFORE` vs `AFTER` for statement-level triggers:** Both `trg_enrollments_maintenance` and `trg_enrollments_capacity` are statement-level triggers, but they need opposite timing—maintenance mode runs `BEFORE` the statement so a blocked operation stops before touching any rows, whereas the capacity check has to run `AFTER` the statement so it can count the `Active` enrollments after the rows are added or updated.