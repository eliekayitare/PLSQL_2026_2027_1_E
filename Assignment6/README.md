# Assignment 6 — Guarding the Registrar Data (Triggers)

**Course:** INSY 8311 — Database Development with PL/SQL
**Author:** Hornella Murerwa
**Student ID:** 28229
**Branch:** `28229_hornella_murerwa_assignment6`

---

## 1. Package and trigger architecture

```
reg_constants_pkg     (specification only)
        ▲
        │
reg_util_pkg
        ▲                        trg_support_pkg
        │                               ▲
        │                               │
registrar_pkg       report_pkg       <every trigger>
```

- `trg_support_pkg` is new in Assignment 6. It holds the nine `c_err_*` error-code constants, the `raise_error` procedure used by every trigger, and the `set_maintenance_mode` / `is_maintenance_mode` pair that controls the R10 flag in a private package variable.
- The Assignment-5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`) are reused unchanged, except that `report_pkg` is re-published in `05_report_pkg_audit.sql` with a new `audit_report` procedure added.
- Eight triggers enforce rules R1 to R11:

| Trigger                           | Table       | Timing / Level      | Events                           | Rules      |
|-----------------------------------|-------------|---------------------|----------------------------------|------------|
| trg_students_validate             | STUDENTS    | BEFORE / row        | INSERT OR UPDATE                 | R1         |
| trg_enrollments_before_insert     | ENROLLMENTS | BEFORE / row        | INSERT                           | R2, R3, R11|
| trg_enrollments_score             | ENROLLMENTS | BEFORE / row        | INSERT OR UPDATE OF score, grade | R5, R6     |
| trg_courses_protect               | COURSES     | BEFORE / row        | DELETE OR UPDATE OF max_students | R9         |
| trg_enrollments_audit             | ENROLLMENTS | AFTER / row         | INSERT OR UPDATE OR DELETE       | R7         |
| trg_students_status_cascade       | STUDENTS    | AFTER / row (WHEN)  | UPDATE OF status                 | R8         |
| trg_enrollments_capacity          | ENROLLMENTS | AFTER / statement   | INSERT OR UPDATE OF status       | R4         |
| trg_enrollments_maintenance       | ENROLLMENTS | BEFORE / statement  | INSERT OR UPDATE OR DELETE       | R10        |

## 2. `trg_support_pkg` — public and private elements

**Public (specification):**
- Nine error-code constants: `c_err_invalid_student` (-20101), `c_err_student_not_active` (-20102), `c_err_course_full` (-20103), `c_err_invalid_score` (-20104), `c_err_grade_change` (-20105), `c_err_course_in_use` (-20106), `c_err_capacity_too_low` (-20107), `c_err_maintenance_mode` (-20108), `c_err_gpa_too_low` (-20109).
- `raise_error(p_code, p_detail)` — builds the full message and calls `RAISE_APPLICATION_ERROR`.
- `set_maintenance_mode(p_on)` and `is_maintenance_mode` — the only way to change and read the R10 flag.

**Private (body):**
- `g_maintenance BOOLEAN := FALSE` — a package variable holding the R10 state. Keeping it private forces every caller through `set_maintenance_mode`.
- `error_text(p_code) RETURN VARCHAR2` — returns the standard message text for each code. Called only by `raise_error`.

## 3. Firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` — BEFORE / statement. Raises `-20108` if maintenance mode is on.
2. `trg_enrollments_before_insert` — BEFORE / row. Fills defaults (R2), checks R3 and R11.
3. `trg_enrollments_score` — BEFORE / row. Applies R5 and R6.
4. The row is written.
5. `trg_enrollments_audit` — AFTER / row. Writes the audit row.
6. `trg_enrollments_capacity` — AFTER / statement. Runs the `GROUP BY / HAVING` query once; raises `-20103` if any course is now over its `max_students`.

An `INSERT ... SELECT` that inserts many rows runs steps 1 and 6 once, and steps 2 to 5 once per row.

## 4. Baseline numbers (BEFORE any trigger)

- Grade mismatches (R5): **13 rows**
- Courses over `max_students` (R4): **0 rows**
- Students with bad formatting (R1): **0 rows**

The G1 test in Phase 5.1 reduced the grade-mismatch count to **0 rows** by running `UPDATE enrollments SET score = score WHERE score IS NOT NULL`, which fires `trg_enrollments_score` and rebuilds every grade from its score. The `ROLLBACK` at the end of the Go-Live test undid this fix, so the Phase-5.2 re-run shows the 13 mismatches again. Any new change from that point on is cleaned on the fly by the trigger.

## 5. README Question 1 — the mutating-table error

Putting the R4 capacity check inside a row-level trigger on `ENROLLMENTS` raises `ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`. A row-level trigger cannot read or modify its own base table while the firing statement is in progress; the table is in a partially-modified state and the trigger could see inconsistent data.

`trg_enrollments_capacity` is declared **AFTER STATEMENT**. By the time a statement-level trigger runs, every row of the firing statement has been written and the table is stable. One `GROUP BY / HAVING` query across `ENROLLMENTS` finds any course now over its `max_students`, and `raise_error` undoes the whole statement with `-20103`. This also handles a multi-row `INSERT ... SELECT` that would push a course over the limit in one step.

The side script `_q1_mutating_demo.sql` builds a bad row-level version (`trg_enrollments_capacity_bad`) only to capture the ORA-04091 screenshot, then drops it. The submitted schema contains only the correct statement-level trigger.

## 6. README Question 2 — `ALTER TRIGGER` as DDL

`ALTER TRIGGER … DISABLE` and `ALTER TRIGGER … ENABLE` are DDL statements. Every DDL statement in Oracle issues an implicit `COMMIT` both before and after it runs. The moment the DDL executes, any uncommitted DML in the session is permanently committed, and no later `ROLLBACK` can undo it.

Running trigger management inside `06_go_live_test.sql` would break the whole test, which relies on `ROLLBACK` at the end to undo G1 to G16 and restore the original 75 enrollments. An `ALTER TRIGGER` in the middle of that transaction would silently commit everything done so far, the `ROLLBACK` would have nothing to undo, and the schema would be left in a changed state. `07_trigger_management.sql` is therefore a separate script, run only after the Go-Live test has finished and rolled back.

## 7. README Question 3 — which `registrar_pkg` checks are now redundant

The triggers now enforce R3 (`trg_enrollments_before_insert`), R4 (`trg_enrollments_capacity`) and R11 (`trg_enrollments_before_insert`) at the database level. Inside `registrar_pkg.enroll_student`, the parts of `can_enroll` that return `'STUDENT NOT ACTIVE'`, `'COURSE FULL'` and `'GPA TOO LOW'` are redundant: the trigger would stop the same bad row.

They are kept, for four reasons:

1. The caller receives a readable string through the `p_message OUT` parameter (`Rejected: STUDENT NOT ACTIVE`). The trigger raises `ORA-20102` and ends the PL/SQL block with an unhandled exception; keeping the pre-check lets a UI present a clear message without parsing an Oracle error.
2. The pre-check runs before the `INSERT`, so no sequence value is consumed, no audit row is written for the rejected attempt from the normal path, and the session rejection counter is updated as intended.
3. `can_enroll` also enforces R2 (duplicate enrollment), which no trigger covers. Removing the whole function to drop the three redundant branches would lose R2 enforcement from the module.
4. The trigger is the last line of defence against callers that bypass the package (plain SQL in SQL Developer, an ETL job, a script hitting the database directly). The package's own check protects normal callers and keeps the error presentation uniform.

## 8. Lessons learned

- A dedicated support package for errors (`trg_support_pkg`) keeps every trigger short; adding a new rule is a one-line change in the specification.
- `INSERTING / UPDATING / DELETING` predicates work inside a trigger's PL/SQL body but not inside a SQL `VALUES` clause; building the row in variables first solves the compilation error.
- A `WHEN` clause on `trg_students_status_cascade` moves a conditional out of the body and lets Oracle skip the trigger when the status did not actually change.
- Statement-level triggers remove the mutating-table trap for any rule that needs to look across rows of the same table.

## 9. Challenges faced

- The audit trigger first failed to compile with `ORA-00920: invalid relational operator` because `CASE WHEN INSERTING THEN … END` was used inside the `VALUES` list. The predicates must be evaluated in PL/SQL variables before the `INSERT`.
- `trg_courses_protect` runs for two different events (`DELETE` and `UPDATE OF max_students`); the body uses the `DELETING` and `UPDATING` predicates to run the right check for each path.
- The `g_maintenance` variable is kept private: a public variable would let any query flip the flag and bypass R10.
- `ENROLLMENTS.ENROLLMENT_ID` has no default or identity column, so every INSERT in the Go-Live test calls `enrollment_seq.NEXTVAL` explicitly.

## 10. File manifest and run order

```
01_setup_and_baseline.sql
02_trg_support_pkg.sql
03_validation_triggers.sql
04_audit_cascade_triggers.sql
05_report_pkg_audit.sql
06_go_live_test.sql
07_trigger_management.sql
```

`_q1_mutating_demo.sql` is a side script used once to capture the ORA-04091 screenshot for README Q1.

## 11. Go-Live test result table

| Test | Statement (plain SQL)                                                   | Expected                                                | Actual |
|------|-------------------------------------------------------------------------|---------------------------------------------------------|--------|
| G1   | `UPDATE enrollments SET score = score WHERE score IS NOT NULL`          | 71 rows updated; 0 grade mismatches after               | PASS   |
| G2   | INSERT student `'  jane '`, `' DOE'`, `'Jane.Doe@Email.com'`, no status | Stored as Jane / Doe / jane.doe@email.com / Active      | PASS   |
| G3   | INSERT student with email `'jane.doe-at-email'`                         | -20101 (invalid student)                                | PASS   |
| G4   | `UPDATE students SET status = 'Expelled' WHERE student_id = 1001`       | -20101 (invalid student)                                | PASS   |
| G5   | INSERT enrollment (1010, 103), no date or status                        | Inserted with today's date and status Active            | PASS   |
| G6   | INSERT enrollment (1016, 110)                                           | -20109 (GPA too low)                                    | PASS   |
| G7   | `UPDATE students SET status = 'Suspended' WHERE student_id = 1049`      | 1 enrollment set to Dropped                             | PASS   |
| G8   | INSERT enrollment (1049, 105)                                           | -20102 (student not active)                             | PASS   |
| G9   | `UPDATE courses SET max_students = 3 WHERE course_id = 115`             | Allowed (3 Active enrollments)                          | PASS   |
| G10  | INSERT enrollment (1020, 115)                                           | -20103 (course full); insert undone                     | PASS   |
| G11  | `UPDATE courses SET max_students = 2 WHERE course_id = 115`             | -20107 (capacity too low)                               | PASS   |
| G12  | UPDATE the G5 enrollment SET score = 87.3                               | Stored as 87.5, grade B                                 | PASS   |
| G13  | `UPDATE enrollments SET score = 105 WHERE enrollment_id = 5`            | -20104 (invalid score)                                  | PASS   |
| G14  | `UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5`            | -20105 (grade change)                                   | PASS   |
| G15  | `DELETE FROM courses WHERE course_id = 101`                             | -20106 (course in use)                                  | PASS   |
| G16  | Maintenance mode on, DELETE enrollment 75, maintenance mode off         | -20108 (maintenance mode)                               | PASS   |
| G17  | Count ENROLLMENT_AUDIT rows by action for this run                      | I=1, U=73, D=0                                          | PASS   |
| G18  | After ROLLBACK                                                          | 75 enrollments, 50 students, course 115 = 35 seats, 0 audit rows | PASS |
