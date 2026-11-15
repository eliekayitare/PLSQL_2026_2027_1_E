# AUCA Registrar Module – Assignment 4 (INSY 8311)

**Names:** SINGIZWA Benitha | **ID:** 27908
**Branch:** `27908_Singizwa_Benitha_Assignment4`
**Database:** Oracle Database XE 21c, pluggable database `XEPDB1`, user `lecturer`

The Registrar Module is a set of stored functions and procedures that apply the
university's enrollment, scoring and GPA rules (R1-R9) every time, so staff never
edit the tables by hand. Every enrollment, rejection, score change and GPA change
is written to `REGISTRAR_LOG`.


## 1. How the module is organised

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table (CHECK on `action`), `REGISTRAR_LOG_SEQ`, three baseline SQL queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` + SELECT proofs |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas` (cursor FOR loop), `pr_course_report` (explicit outer + parameterised inner cursor) |
| `05_registration_day_test.sql` | 4 | Seven-step integration test, ends with `ROLLBACK` |

## 2. Design decisions

- **`fn_can_enroll` returns `VARCHAR2`, not `BOOLEAN`.**
  A BOOLEAN can only say *yes/no*; the Registrar also needs to know *why* ('COURSE FULL', 'GPA TOO LOW', …),
  and that reason is what `pr_enroll_student` writes to the log and shows in its message. More importantly,
  **`BOOLEAN` is a PL/SQL-only type** (up to Oracle 21c XE, which is what the lab uses): SQL has no BOOLEAN datatype.
  Calling a BOOLEAN function inside a SELECT, e.g. `SELECT fn_is_ok(1010,103) FROM dual`, fails with
  `ORA-06552: PL/SQL: Statement ignored` and `ORA-06553: PLS-382: expression is of wrong type`. A VARCHAR2 result
  works in SQL, PL/SQL, reports and `WHERE` clauses alike. (Oracle 23ai added a SQL BOOLEAN, but the module should run on the lab database.)
- **Functions never change data**, so they can be used inside SELECT statements (Phase 1 proofs, Phase 0 style queries).
  All writes are in procedures.
- **No COMMIT/ROLLBACK in any function or procedure (R9).** The caller (the Phase 4 script) owns the transaction,
  which is what lets the test end with `ROLLBACK` and be repeated with identical results.
- **Single logging point.** All procedures call `pr_log_action`; `USER` and `SYSDATE` come from the column defaults of `REGISTRAR_LOG` (R8).
- **`%TYPE` everywhere** a value comes from a column, so the code follows the table if a column size changes.
- **`pr_round_score` uses `IN OUT`** so that a single variable goes in as 87.3 and comes back as 87.5 (`ROUND(x*2)/2`).
- **`pr_record_score` validates first, then updates**, and uses `SQL%ROWCOUNT = 0` to detect a missing enrollment,
  as required, instead of selecting first.
- **ALREADY ENROLLED (R2)** counts any existing enrollment row of that student in that course, whatever its status,
  so a student cannot get a second row. `DUP_VAL_ON_INDEX` is handled in `pr_enroll_student` as a safety net.
- **R4** takes the first digit found in the course code (`REGEXP_SUBSTR(code,'[0-9]')`), so it works for any
  department prefix (CS501, ENG512, …). A NULL GPA is treated as 0.
- **Graded** means `score IS NOT NULL`.
- **Batch procedure** counts a GPA as "changed" when the old and new values differ (NULL-safe with `NVL`).
- **Report** counts grades with `CASE fn_letter_grade(score)` inside the inner loop, so it stays correct even if a stored `grade` is stale.


## 3. Lessons learned

- Putting each rule in exactly one function/procedure makes the code short and every other object trivially correct.
- Parameter modes matter: `OUT` for results, `IN OUT` when the same variable is read and changed (`pr_round_score`).
- Positional vs. named notation, and `DEFAULT` values, make calls such as `pr_recalculate_all_gpas(p_min_graded => 3, …)` readable.
- Functions callable from SQL must be side-effect free; that is the reason all inserts/updates live in procedures.
- A transaction controlled by the caller (no COMMIT inside the module) makes tests repeatable.

## 4. Challenges faced
- Making sure Phase 3 does not leave changed GPAs behind (ROLLBACK after each call).
- Deciding what counts as "graded" and as an "Active enrollment" and applying it consistently.
- Testing the rejection paths without touching real data (solved with the single-transaction test + `ROLLBACK`).

