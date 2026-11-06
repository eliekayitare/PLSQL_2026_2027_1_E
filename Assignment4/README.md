# Assignment 4 – The AUCA Registrar Module

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Keza Uluat Kendra | **ID:** 29083
**Branch:** `29083_keza_kendra_assignment4`

## 1. What the module does

The Registrar's Office no longer edits STUDENTS and ENROLLMENTS by hand. Staff call
stored functions and procedures that check the business rules (R1–R9) every time and
write every change to `REGISTRAR_LOG`.

## 2. How the module is organised

Run the scripts in this order on a fresh lab database (schema `lecturer`, PDB `XEPDB1`):

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table, `REGISTRAR_LOG_SEQ`, three baseline SQL queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` + one SELECT that uses all of them |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` + tests |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` + tests |
| `05_registration_day_test.sql` | 4 | Registration Day integration test (one transaction, ends with ROLLBACK) |

### Dependency map

```
pr_enroll_student  -> fn_can_enroll -> fn_seats_left
                   -> fn_student_name
                   -> pr_log_action
pr_record_score    -> pr_round_score
                   -> fn_letter_grade
                   -> pr_log_action
pr_recalculate_gpa -> fn_student_average
                   -> pr_log_action
pr_recalculate_all_gpas -> pr_recalculate_gpa
pr_course_report   -> fn_seats_left, fn_letter_grade
```

Every rule is written once and reused. For example, the seat count lives only in
`fn_seats_left`; `fn_can_enroll` and `pr_course_report` call it instead of counting again.
Every log row is written only through `pr_log_action`.

## 3. Design decisions

**Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN**

- A BOOLEAN can only say yes or no. The caller also needs to know *why* an enrollment is
  refused (`STUDENT NOT ACTIVE`, `COURSE FULL`, …). A VARCHAR2 carries the reason, which
  `pr_enroll_student` puts in the message and in the log.
- BOOLEAN is a PL/SQL-only type. SQL (in Oracle XE 21c and earlier) has no BOOLEAN column
  type, so a function returning BOOLEAN cannot be called from a SELECT. Trying
  `SELECT fn_x(1001, 101) FROM dual` with a BOOLEAN function fails with
  `ORA-06552: PL/SQL: Statement ignored` / `ORA-06553: PLS-382: expression is of wrong type`.
  With VARCHAR2 the Registrar can run `SELECT fn_can_enroll(student_id, 103) FROM students`.

**Other decisions**

- **No COMMIT/ROLLBACK in any object (R9).** The calling program decides. The test
  sections of scripts 03 and 04 end with ROLLBACK, so Phase 4 always starts from the
  original data (otherwise 1001's GPA would already be changed and T12 would fail).
- **Functions never change data**, so they can be used inside SELECT statements.
- **`%TYPE` everywhere** a parameter or variable holds a column value, so the code follows
  the table if a column size changes.
- **R4 check:** `SUBSTR(REGEXP_SUBSTR(course_code, '[0-9]+'), 1, 1) = '5'` takes the first
  digit of the number in the code, so it works for `CS501`, `ENG510`, etc.
- **R5 rounding:** `ROUND(score * 2) / 2` gives the nearest 0.5 (87.3 → 87.5, 91.2 → 91).
- **R7:** `LEAST(ROUND(avg / 25, 2), 4)`; the GPA is only updated and logged when the new
  value is different from the stored one.
- **`pr_record_score`** reads the old score first (for the log), then uses `SQL%ROWCOUNT`
  after the UPDATE to detect an enrollment ID that does not exist.
- **Logging of rejected requests** keeps the student and course IDs even when they do not
  exist (e.g. 9999 / 999), because `REGISTRAR_LOG` has no foreign keys. This is
  intentional: the log must record bad requests too.
- **Phase 4 log count** uses the highest `log_id` before the run, so only rows created by
  this run are counted. Sequences are not rolled back, so after ROLLBACK no row has a
  higher `log_id`.

## 4. Phase 3 comparison with the Phase 0 GPA check

| Run | Changed | Unchanged |
|---|---|---|
| `pr_recalculate_all_gpas` (default, `p_min_graded = 1`) | 47 | 0 |
| `pr_recalculate_all_gpas(p_min_graded => 3, …)` | 5 | 0 |
| Phase 0 GPA check (difference > 0.5) | 1 row (student 1050) | |

The Phase 0 query only lists students whose GPA is off by **more than 0.5**, while the
procedure counts **every** change, even 0.01. That is why 47 GPAs changed but only one student
appeared in the Phase 0 check. With `p_min_graded => 3`, students with fewer than 3 graded
courses are skipped, so only 5 changed.

## 4b. Phase 4 results that differ from the expected ones

| Test | Expected | My result |
|---|---|---|
| T13 | 2.80 -> 3.05 | 2.80 -> 3.50 |
| T15 | 75 enrollments | 70 enrollments, 0 test log rows |

My ENROLLMENTS table already had 70 rows before the test (the Active enrollments in my
Phase 0 capacity query also add up to 70), and it is back to 70 after ROLLBACK, so the
rollback works. My lab data has 5 fewer enrollment rows than the lecturer's. The same
difference explains T13: 3.50 x 25 = 87.50, so in my data 1010's only graded score is the
new 87.5, while the expected 3.05 (average 76.25) needs another graded enrollment for 1010
that my data does not have. All other tests (T1–T12, T14) match exactly.

## 5. Lessons learned

- Parameter modes: IN for input, OUT for results (`p_message`, `p_old_gpa`), IN OUT when the
  same variable goes in and comes back changed (`pr_round_score`).
- DEFAULT values and named notation make calls clearer and let you skip parameters
  (`pr_course_report`, `pr_recalculate_all_gpas(p_min_graded => 3, …)`).
- Putting the rules in one place (functions) and reusing them avoids copy-paste bugs.
- Leaving COMMIT to the caller makes the whole Registration Day test repeatable.
- Explicit cursors (OPEN/FETCH/CLOSE) and cursors with parameters are useful for
  master–detail reports.

## 6. Challenges

- Getting the test scripts to be repeatable: the Phase 2 and Phase 3 tests change data, so
  they had to end with ROLLBACK or Phase 4 would give different results.
- Counting only this run's log rows, since the sequence keeps increasing after ROLLBACK.
- Printing department totals correctly in the report when it runs for all departments
  (detecting the change of department while fetching).
- Making sure a rejected score leaves the row unchanged and is still logged.
