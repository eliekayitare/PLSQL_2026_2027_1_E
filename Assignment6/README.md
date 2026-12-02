# Assignment 6 – Guarding the Registrar Data (Triggers)

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Keza Uluat Kendra | ID: 29083
**Branch:** 29083_keza_kendra_assignment6

## How to run

Run the scripts in order as the `lecturer` user on XEPDB1 (F5 in SQL Developer). The Assignment 5 packages (reg_constants_pkg, reg_util_pkg, report_pkg) must already exist.

| Script | Phase | What it does |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | Creates ENROLLMENT_AUDIT (column types read from ENROLLMENTS) and ENROLLMENT_AUDIT_SEQ, runs 3 baseline queries |
| 02_trg_support_pkg.sql | 1 | trg_support_pkg: error-code constants, raise_error, maintenance mode + test block |
| 03_validation_triggers.sql | 2 | 4 BEFORE row triggers (R1, R2, R3, R5, R6, R9, R11) |
| 04_audit_cascade_triggers.sql | 3 | Audit, cascade, capacity and maintenance triggers (R4, R7, R8, R10) + the README question 1 demo |
| 05_report_pkg_audit.sql | 4 | report_pkg re-created with audit_report |
| 06_go_live_test.sql | 5 | Go-Live test G1–G18 with plain SQL, then ROLLBACK |
| 07_trigger_management.sql | 5 | USER_TRIGGERS list, disable/enable test, validity check, baseline again |

## Phase 0 baseline results

| Query | Rows before the triggers |
|---|---|
| Grade mismatches | **13** (e.g. enrollment 2: score 88, stored A, correct B) |
| Courses over capacity | **0** – no course has more Active enrollments than max_students |
| Formatting problems (e-mail / name case) | **0** |

When I ran the baseline again at the end (script 07) it still showed 13 mismatches. This is expected: test G1 fixed all of them (mismatches went to 0), but the Go-Live test ends with ROLLBACK, so the fix was undone. Running `UPDATE enrollments SET score = score WHERE score IS NOT NULL; COMMIT;` once would clean the data for good, because the score trigger recalculates every grade.

## How the triggers work together

| Trigger | Table | Timing / level | Events | Rules |
|---|---|---|---|---|
| trg_students_validate | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| trg_students_status_cascade | STUDENTS | AFTER / row + WHEN | UPDATE OF status | R8 |
| trg_enrollments_maintenance | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |
| trg_enrollments_before_insert | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| trg_enrollments_score | ENROLLMENTS | BEFORE / row | INSERT OR UPDATE OF score, grade | R5, R6 |
| trg_enrollments_audit | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| trg_enrollments_capacity | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| trg_courses_protect | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |

- **BEFORE row triggers** clean and check each row before it is written (they can change `:NEW`).
- **AFTER row** (audit) only records what really happened, so a rejected row is never audited.
- **Statement-level triggers** handle rules that do not depend on one row (maintenance mode) or that must look at the whole table (capacity).
- Every error goes through `trg_support_pkg.raise_error` with a `c_err_` constant, so all messages look the same, e.g. `ORA-20103: Course is full: ENG101 has 4 of 3 seats taken`.
- The triggers reuse the Assignment 5 packages: `reg_util_pkg.round_score`, `reg_util_pkg.letter_grade` and the constants in `reg_constants_pkg` (Active status, score range, 500-level limits, minimum GPA).
- **Cascade chain (R8):** when a student is updated from Active to something else, `trg_students_status_cascade` updates his Active enrollments to Dropped. That UPDATE on ENROLLMENTS fires the ENROLLMENTS triggers too: maintenance check, audit (one 'U' row, status Active -> Dropped) and the capacity check. Test G7 showed this: enrollment 59 got an audit line `status Active -> Dropped`.

### Firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` – BEFORE statement: stops everything if maintenance mode is on.
2. `trg_enrollments_before_insert` – BEFORE row: fills date and status (R2), checks Active student (R3) and 500-level GPA (R11).
3. `trg_enrollments_score` – BEFORE row: validates and rounds the score, derives the grade (R5). It is created with `FOLLOWS trg_enrollments_before_insert`, so this order is guaranteed and not left to Oracle.
4. The row is written and the constraints (primary key, foreign keys, unique) are checked.
5. `trg_enrollments_audit` – AFTER row: writes the 'I' row into ENROLLMENT_AUDIT (R7).
6. `trg_enrollments_capacity` – AFTER statement: checks that no course is over capacity (R4). If one is, the whole statement is undone, including the audit row from step 5.

## Design decisions

- **ENROLLMENT_AUDIT column types are derived**, not typed: script 01 reads the types of STATUS, SCORE and GRADE from USER_TAB_COLUMNS and builds the CREATE TABLE with EXECUTE IMMEDIATE, so the audit table always matches ENROLLMENTS (VARCHAR2(20), NUMBER(5,2), VARCHAR2(2)).
- **trg_support_pkg also holds the student/enrollment status names** (`c_status_inactive`, `c_status_suspended`, `c_status_graduated`, `c_status_dropped`) so no status text is typed in the triggers. 'Active' comes from `reg_constants_pkg.c_status_active`.
- **The WHEN clause of the cascade trigger uses the literal 'Active'.** A WHEN clause is a SQL condition and cannot read package constants, so this is the only place the word is typed.
- **Maintenance flag is private** in the package body (`g_maintenance_mode := FALSE`) and can only change through `set_maintenance_mode`. It lives in session memory, so it only affects the session that switched it on.
- **E-mail:** an empty e-mail is allowed (the column is nullable); a given e-mail must have text before '@' and a '.' after it.
- **trg_enrollments_before_insert** ignores NO_DATA_FOUND for an unknown student or course, because the foreign keys already reject those rows.
- **G10 message:** the capacity trigger runs *after* the row is inserted, so it sees 4 Active enrollments in a 3-seat course (“ENG101 has 4 of 3 seats taken”) and the statement is undone.

## README question 1 – Capacity check in a row-level trigger

In script 04 I first created `trg_q1_capacity_row_demo`, a BEFORE INSERT **row** trigger that counts the Active enrollments of the course in ENROLLMENTS, and tested it with an `INSERT INTO enrollments ... SELECT ... FROM enrollments` statement. It failed with:

```
ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_Q1_CAPACITY_ROW_DEMO", line 5
ORA-04088: error during execution of trigger 'LECTURER.TRG_Q1_CAPACITY_ROW_DEMO'
```

**What it means:** while a statement is changing ENROLLMENTS, the table is "mutating" – it is half-way through being changed. A row-level trigger fires in the middle of that statement, so if it reads the same table it could see some new rows and not others, and the count would be wrong. Oracle refuses this and raises ORA-04091.

**Why the statement-level trigger solves it:** `trg_enrollments_capacity` is an AFTER **statement** trigger. It fires once, after the whole statement has finished, when the table is no longer mutating. It can safely run one GROUP BY / HAVING query over all of ENROLLMENTS, and if any course is over capacity it raises -20103, which undoes the whole statement. After the demo I dropped the row trigger.

## README question 2 – ALTER TRIGGER is DDL

ALTER TRIGGER is a DDL statement, and Oracle runs every DDL statement with an **implicit COMMIT before and after** it. Any uncommitted INSERT, UPDATE or DELETE in the session is made permanent the moment ALTER TRIGGER runs, and can no longer be rolled back.

The Go-Live test depends on doing all its changes in one transaction and then proving with ROLLBACK that the data is back to its original state. If the test script contained an ALTER TRIGGER, it would commit the test data half-way through (fake students, the G5 enrollment, the suspended student…) and the final ROLLBACK would have nothing to undo. That is why trigger management is in a separate script (07). In 07 the disable test is safe: the DDL runs first, then the UPDATE, then the ROLLBACK, and only then the ENABLE.

## README question 3 – Redundant checks in registrar_pkg

`registrar_pkg.can_enroll` from Assignment 5 checks **STUDENT NOT ACTIVE** (R3 here), **COURSE FULL** (R4) and **GPA TOO LOW** (R11). The triggers now enforce the same three rules for every insert, so these checks are redundant for protecting the data.

I would **keep them**:
- The procedure returns a friendly OUT message (`Rejected: COURSE FULL`) instead of an exception, and the Assignment 5 interface promises that.
- The procedure logs rejected enrollments in REGISTRAR_LOG and counts them in the session summary; a trigger error would skip that.
- It checks before trying the insert, so no work is done and undone.

The triggers are the safety net for people who bypass the module; the package is the friendly front door. The rule values are not duplicated, because both use the same constants in reg_constants_pkg.

## Go-Live test results (Phase 5)

| Test | Expected | Actual |
|---|---|---|
| G1 | 71 rows updated; grade-mismatch query returns 0 rows | 66 rows updated, grade mismatches now 0 * |
| G2 | Jane / Doe / jane.doe@email.com / Active | PASS – student 1051 stored as Jane / Doe / jane.doe@email.com / Active |
| G3 | -20101 | PASS – ORA-20101: Invalid student data: e-mail 'jane.doe-at-email' needs an @ and a . after it |
| G4 | -20101 | PASS – ORA-20101: Invalid student data: status 'Expelled' is not allowed |
| G5 | Inserted with today's date and status Active | PASS – enrollment 76 inserted with date 2026-12-02 and status Active ** |
| G6 | -20109 | PASS – ORA-20109: GPA too low for a 500-level course: student 1016 has GPA 2.70, CS501 needs 3.0 |
| G7 | 1 enrollment set to Dropped | PASS – 1 enrollment of student 1049 now Dropped |
| G8 | -20102 | PASS – ORA-20102: Student is not active: student 1049 is Suspended |
| G9 | Allowed (3 Active enrollments) | PASS – max_students = 3 allowed (3 Active enrollments) |
| G10 | -20103, insert undone | PASS – ORA-20103: Course is full: ENG101 has 4 of 3 seats taken; 0 rows left for 1020 in 115 |
| G11 | -20107 | PASS – ORA-20107: ENG101 has 3 Active enrollments, max_students 2 is too low |
| G12 | 87.5, grade B | PASS – enrollment 76 stored as 87.5, grade B |
| G13 | -20104 | PASS – ORA-20104: Invalid score: score 105 must be between 0 and 100 |
| G14 | -20105 | PASS – ORA-20105: Grade cannot be changed without the score |
| G15 | -20106 | PASS – ORA-20106: Course still has enrollments: CS101 still has 9 enrollment(s) |
| G16 | -20108 | PASS – ORA-20108: Enrollments are in maintenance mode: DELETE on ENROLLMENTS is blocked |
| G17 | I = 1, U = 73, D = 0 | I = 1, U = 68, D = 0 * |
| G18 | 75 enrollments, 50 students, 115 back to 35, no audit rows | 70 enrollments (same as before), 50 students, 115 back to 35, 0 audit rows * |

\* **Why G1, G17 and G18 differ:** my ENROLLMENTS table has 70 rows instead of 75. Enrollment IDs 8, 20, 26, 50 and 70 were deleted while I was testing Assignment 4 and could not be recovered. So only 66 enrollments are graded (not 71), G17 counts 66 + 1 (G7 cascade) + 1 (G12) = 68 updates, and G18 returns to the 70 rows I started with. The triggers behave exactly as required.

\** **G5 on the first run:** the first time, my test printed FAIL even though the row was correct. ENROLLMENT_DATE has a default of SYSDATE, which keeps the time of day, and I compared it with TRUNC(SYSDATE) (midnight). I changed the test to compare `TRUNC(v_date) = TRUNC(SYSDATE)` and it passed.

## Lessons learned

- Triggers protect the data no matter how it is changed – plain SQL in G1–G16 could not break any rule.
- BEFORE row triggers can fix data (`:NEW.grade`, `:NEW.email`), AFTER triggers can only react.
- A row trigger must not read its own table (ORA-04091); rules that look at many rows belong in a statement trigger.
- One central `raise_error` makes every error message look the same and keeps error numbers out of the triggers.
- DDL commits, so trigger management must never be mixed with a test that needs ROLLBACK.
- A cascade from one table fires the triggers of the other table too – the audit trail recorded the Dropped enrollment automatically.

## Challenges

- **Missing data:** 70 enrollments instead of 75 changed the numbers in G1, G17 and G18 (explained above).
- **G5 date test:** the DEFAULT SYSDATE on the column kept the time, so my first date comparison was wrong.
- **PROMPT lines ending in "-":** in script 07 my headings `PROMPT ----- ... -----` ended with a hyphen, which SQL Developer treats as "continue on the next line", so the baseline queries were swallowed into the PROMPT and failed. Changing the headings to end in `=====` fixed it.
- **Mutating table:** I had to understand why the capacity rule cannot be in the row trigger (question 1).
