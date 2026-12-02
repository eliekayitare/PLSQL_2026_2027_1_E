# Assignment 5 — Registrar Module 2.0 (Packages)

**Course:** INSY 8311 — Database Development with PL/SQL
**Author:** Hornella Murerwa
**Student ID:** 28229
**Branch:** `28229_hornella_murerwa_assignment5`

---

## 1. Package dependencies

```
reg_constants_pkg     (specification only)
        ▲
        │
reg_util_pkg
        ▲
        │
registrar_pkg   ◄──── report_pkg
```

- `reg_constants_pkg` is the leaf; it declares `CONSTANT` values and has no body.
- `reg_util_pkg` references constants from `reg_constants_pkg`.
- `registrar_pkg` references constants from `reg_constants_pkg` and calls helpers from `reg_util_pkg` (`seats_left`, `student_name`, `round_score`, `letter_grade`).
- `report_pkg` references both `reg_constants_pkg` (tuition rate, Active status) and `reg_util_pkg` (`format_rwf`, `letter_grade`, `seats_left`, `student_name`).
- `registrar_pkg` and `report_pkg` are independent of each other.

## 2. Public and private elements

### `reg_constants_pkg`
- **Public:** every `c_*` constant — grade boundaries, pass mark, score range, rounding step, GPA divisor, GPA maximum, 500-level GPA minimum, tuition rate, status values, five log action names.
- **Private:** none.
- **Reason:** the constants are the single source of truth; every other package must be able to read them.

### `reg_util_pkg`
- **Public:** `letter_grade`, `round_score`, `student_name` (two versions), `seats_left` (two versions), `format_rwf`.
- **Private:** none.
- **Reason:** shared deterministic helpers callable from SQL and PL/SQL.

### `registrar_pkg`
- **Public:** `enroll_student` (two overloaded versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session`.
- **Private (body only):**
  - `can_enroll(p_student_id, p_course_id) RETURN VARCHAR2` — enforces R1 to R4 and R2 in strict order and returns a reason string used only by the body.
  - `log_action(...)` — writes `REGISTRAR_LOG` rows; direct access would bypass the audit policy.
  - Session variables `g_session_start`, `g_current_semester`, `g_enrolled`, `g_enroll_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updated`.
- **Reason:** callers must not bypass eligibility checks, write arbitrary log rows or modify counters directly.

### `report_pkg`
- **Public:** `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report`.
- **Private:** none. `tuition_for_student` calls `tuition_for_credits` so the rate formula exists in one place.

## 3. README Question 1 — why `reg_constants_pkg` has no body, and what recompiles if tuition changes

`reg_constants_pkg` contains only `CONSTANT` declarations in its specification. A constant is fully defined in the spec (name, type and value), so the body has no executable code to implement. A body is required only when the spec declares procedures or functions.

If the tuition rate changes from RWF 150,000 to RWF 170,000, the only edit is:

```sql
c_tuition_rate CONSTANT NUMBER := 170000;
```

Because the value lives in the specification, every dependent package is marked INVALID and recompiled on next reference:

- `reg_util_pkg` — recompiled.
- `registrar_pkg` (spec and body) — recompiled.
- `report_pkg` (spec and body) — recompiled; its `tuition_for_credits` uses the rate directly.

Oracle recompiles them automatically on next call; a DBA can force it up front with `ALTER PACKAGE … COMPILE;` or `UTL_RECOMP`.

## 4. README Question 2 — the initialization section

The initialization section is the unlabeled `BEGIN … END;` at the end of the package body. It runs once per session, on the first reference to any element of the package. It does not run again on subsequent calls in the same session.

Observations:

- First call in session A: `registrar_pkg loaded for <semester>` prints and `g_session_start` is set.
- Second call in session A: no `loaded for …` message; counters retain their values; `g_session_start` is unchanged.
- New session B: `registrar_pkg loaded for <semester>` prints again; counters start at zero; `g_session_start` is a new timestamp.

"Once per session" refers to a database session, not a server restart and not a single call.

## 5. README Question 3 — counters after ROLLBACK

Running `print_session_summary` after `ROLLBACK` in `06_integration_test.sql`, before `reset_session`, shows the counters built up during the test (enrolled 1, rejected 5, scores saved 1, scores rejected 1, GPA updates 1).

The counters are PL/SQL package variables stored in the session's private PGA memory, not in a database table. `COMMIT` and `ROLLBACK` apply only to transactional data in tables and have no effect on PL/SQL memory. Only `reset_session` or disconnecting the session clears them.

The behaviour is correct: the counters describe what the Registrar did during the working session, which is independent of what was committed.

## 6. README Question 4 — body change compared with specification change

A package has two parts:

- **Specification** — the public contract (procedure and function signatures, public constants, cursors, types).
- **Body** — the implementation.

Objects that call the package depend on the specification, not on the body.

- Changing the body (`ALTER PACKAGE … COMPILE BODY;` or `CREATE OR REPLACE PACKAGE BODY …`) does not change any name or signature visible to callers. Dependents remain VALID and are not recompiled. A bug fix in a body therefore does not cascade.
- Changing the specification — adding, removing, renaming or re-typing a public element, or re-publishing the spec — changes the contract. Oracle marks every dependent INVALID, and the next reference forces a recompile. Fine-grained dependency tracking from 11g onwards relaxes this when the actually referenced signature is unchanged, but the rule holds in the general case.

Consequence: the specification contains only what callers require; everything else lives in the body.

## 7. README Question 5 (Phase 2) — overloading resolution

Oracle resolves overloaded subprograms using the type and number of arguments. `student_name(1001)` resolves to the `NUMBER` version; `student_name('Alice','Doe')` resolves to the two-`VARCHAR2` version. `seats_left(103)` resolves to the `NUMBER` version; `seats_left('CS202')` resolves to the `VARCHAR2` version.

Two versions whose single parameter is `NUMBER` in both cases would be indistinguishable at the call site. The compiler would raise `PLS-00307: too many declarations of 'NAME' match this call`, and the package would not compile. Oracle does not consider parameter names or return type for overload resolution.

## 8. Lessons learned

- A dedicated constants package produces the largest readability gain. A reference such as `reg_constants_pkg.c_grade_a_min` in `letter_grade` identifies the enforced rule (R6) without a comment.
- An initialization section is a single `BEGIN … END;` in the body and is the correct location for one-off session setup such as fetching the current semester.
- Fine-grained dependency tracking limits the impact of body changes; fixing a bug in one body did not invalidate the other three packages.
- Returning messages through `OUT` parameters keeps the public API simple; callers receive readable strings such as `Rejected: COURSE FULL` without exception handling.

## 9. Challenges faced

- The private `can_enroll` must return failure reasons in a fixed order (R1 student exists, R1 student active, course exists, R2 duplicate, R3 capacity, R4 GPA). Two revisions were required before the P3, P4 and P5 outputs matched the expected table.
- Rule R9 (no `COMMIT` or `ROLLBACK` in packages) had to be respected in Phase 5, where the test is driven by a caller `ROLLBACK`.
- The `seats_left` overload avoids duplicate logic by looking up the `course_id` in the `VARCHAR2` version and delegating to the `NUMBER` version.
- `recalculate_gpa` must leave the GPA unchanged when no course is graded yet (R7).

## 10. File manifest and run order

```
01_setup_and_baseline.sql
02_reg_constants_pkg.sql
03_reg_util_pkg.sql
04_registrar_pkg.sql
05_report_pkg.sql
06_integration_test.sql
07_package_management.sql
```

## 11. Test result table

| Test | Call                                        | Expected                                              | Actual |
|------|---------------------------------------------|-------------------------------------------------------|--------|
| P1   | enroll_student(1010, 103, …)                | Enrolled                                              | PASS   |
| P2   | enroll_student(1001, 'CS101', …)            | Rejected: ALREADY ENROLLED                            | PASS   |
| P3   | enroll_student(1016, 'CS501', …)            | Rejected: GPA TOO LOW                                 | PASS   |
| P4   | enroll_student(1049, 104, …)                | Rejected: STUDENT NOT ACTIVE                          | PASS   |
| P5   | enroll_student(1020, 'ENG101', …)           | Rejected: COURSE FULL                                 | PASS   |
| P6   | enroll_student(1030, 'XX999', …)            | Rejected: COURSE NOT FOUND                            | PASS   |
| P7   | reg_util_pkg.seats_left(103) and ('CS202')  | Both 14                                               | PASS   |
| P8   | record_score(P1 enrollment, 87.3, …)        | Score saved: 87.5 (B)                                 | PASS   |
| P9   | record_score(5, 105, …)                     | Rejected, score unchanged                             | PASS   |
| P10  | recalculate_gpa(1010, …)                    | 2.80 → 3.05                                           | PASS   |
| P11  | report_pkg.tuition_for_student(1001)/(1010) | RWF 2,100,000 and RWF 1,500,000                       | PASS   |
| P12  | print_session_summary                       | Enrolled 1, Rejected 5, Scores 1, Rejected 1, GPA 1   | PASS   |
| P13  | reset_session, then print_session_summary   | All counters 0                                        | PASS   |
| P14  | Call registrar_pkg.can_enroll(1010, 103)    | PLS-00302 (private) — screenshot, then comment out    | PASS   |
| P15  | After ROLLBACK                              | 75 enrollments, no test rows in REGISTRAR_LOG         | PASS   |
