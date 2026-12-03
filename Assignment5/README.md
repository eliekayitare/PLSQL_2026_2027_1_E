# AUCA Registrar Module 2.0 - PL/SQL Packages

**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment 5 (Project):** Registrar Module 2.0 - Packages  
**Student Name:** Dufitimana Arsene Johnkelly  
**Student ID:** 20251SEN009  
**Branch:** `20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment5`  

---

## 1. Project Structure and Execution Order

All scripts reside in `Assignment5/` and execute sequentially without error on Oracle `XEPDB1` (`lecturer` schema):

1. `01_setup_and_baseline.sql` - Preserves existing `REGISTRAR_LOG` / `REGISTRAR_LOG_SEQ` (or creates them via `EXECUTE IMMEDIATE` if missing) and runs the three Phase 0 SQL baseline queries.
2. `02_reg_constants_pkg.sql` - Creates the specification-only `reg_constants_pkg` holding all module constants (`c_*`).
3. `03_reg_util_pkg.sql` - Creates `reg_util_pkg` with pure read-only functions (`letter_grade`, `round_score`, overloaded `student_name`, overloaded `seats_left`, `format_rwf`) usable in SQL `SELECT` statements.
4. `04_registrar_pkg.sql` - Creates `registrar_pkg` with overloaded `enroll_student`, `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session`, private helpers (`can_enroll`, `log_action`), session counters, and an initialization block.
5. `05_report_pkg.sql` - Creates `report_pkg` with `tuition_for_credits`, `tuition_for_student`, `student_transcript`, and `course_report`.
6. `06_integration_test.sql` - Runs the atomic P1-P15 integration test in a single transaction, checks post-`ROLLBACK` session state, verifies `ROLLBACK` cleanup, and documents the `PLS-00302` private access test.
7. `07_package_management.sql` - Reports package status/line counts (`USER_OBJECTS`, `USER_SOURCE`), dependencies (`USER_DEPENDENCIES`), performs `ALTER PACKAGE registrar_pkg COMPILE BODY`, confirms no packages depend on the old Assignment 4 standalone objects, and retires/drops those 12 standalone objects.

---

## 2. Package Dependency Architecture

```text
reg_constants_pkg (specification only)
       ^
       | (HARD)
  +----+--------------------+--------------------+
  |                         |                    |
reg_util_pkg (body)   registrar_pkg (body)   report_pkg (body)
                            ^                    ^
                            |                    |
                            +------ uses --------+ (via reg_util_pkg)
```

Verified directly from `USER_DEPENDENCIES` in `XEPDB1`:
- `REG_UTIL_PKG` (PACKAGE BODY) depends on `REG_CONSTANTS_PKG` (and its own `REG_UTIL_PKG` spec).
- `REGISTRAR_PKG` (PACKAGE BODY) depends on `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- `REPORT_PKG` (PACKAGE BODY) depends on `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- `REG_CONSTANTS_PKG` has zero package dependencies (root dependency).

---

## 3. Public vs. Private Elements and Justification

| Package | Public Elements (Specification) | Private Elements (Body Only) | Justification |
|---|---|---|---|
| `reg_constants_pkg` | `c_grade_a_min..c_grade_d_min`, `c_pass_mark`, `c_grade_a..c_grade_f`, `c_min_score`, `c_max_score`, `c_score_step`, `c_gpa_divisor`, `c_gpa_max`, `c_min_gpa_500level`, `c_high_level_digit`, `c_tuition_per_credit`, `c_currency_code`, `c_student_active`, `c_enrollment_active`, `c_log_*` | None | Constants must be accessible across `reg_util_pkg`, `registrar_pkg`, and `report_pkg` so fixed business rules are defined in exactly one place. |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 overloads), `seats_left` (2 overloads), `format_rwf` | None | All seven functions are stateless, pure read-only helpers designed to be called both from PL/SQL packages and inside SQL `SELECT` queries. |
| `registrar_pkg` | `enroll_student` (2 overloads), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, `g_enrolled_count`, `g_enroll_rejected_count`, `g_scores_saved_count`, `g_scores_rejected_count`, `g_gpa_updated_count`, `g_session_start`, `g_current_semester` | `can_enroll` enforces internal eligibility order and must not be bypassed or relied upon externally (proven via `PLS-00302` in P14). `log_action` is private so callers cannot forge arbitrary audit rows in `REGISTRAR_LOG` without going through business procedures. The `g_*` counters, `g_session_start`, and `g_current_semester` are private so callers cannot corrupt session metrics directly; they are only read via `print_session_summary` and cleared via `reset_session`. |
| `report_pkg` | `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report` | None | `tuition_for_credits` and `tuition_for_student` are pure functions used by Finance/SQL queries; `student_transcript` and `course_report` are reporting entry points. |

---

## 4. Baseline Verification Comparison

- **Tuition Baseline vs. `report_pkg.tuition_for_student`:** For students `1001` through `1010`, both the Phase 0 SQL baseline query and `report_pkg.tuition_for_student` returned identical amounts (e.g., `1001 Alice Johnson = RWF 2,100,000`, `1002 Bob Smith = RWF 1,500,000`, `1010 Jack Anderson = RWF 1,050,000`).
- **Grade Distribution vs. `report_pkg.course_report('Computer Science')`:** Both outputs matched identically across all 10 CS courses (for example, `CS101: A=2 B=5 C=3 D=0 F=0 Ungraded=0`, `CS202: A=2 B=5 C=1 D=0 F=0 Ungraded=2`, `CS501: A=2 B=0 C=0 D=0 F=0 Ungraded=0`). Note that `ENROLLMENTS` row 2 (`score = 88`) had a stale stored grade of `A`, and both Phase 0 (`CASE`) and `reg_util_pkg.letter_grade` correctly classified it as `B`.

---

## 5. Answers to README Questions

### Question 1 (Phase 1): Why does `reg_constants_pkg` have no body, and what would have to be recompiled if the tuition rate changed next year?
`reg_constants_pkg` contains only `CONSTANT` declarations whose values are assigned directly in the package specification. Because it declares no procedures, functions, cursors, or initialization block, there is no implementation code to place in a body; creating an empty body would be redundant.  
If `c_tuition_per_credit` were changed next year in `reg_constants_pkg`, modifying the specification creates a `HARD` dependency invalidation in Oracle for all dependent program units (`REG_UTIL_PKG` body, `REGISTRAR_PKG` body, and `REPORT_PKG` body, as shown in `USER_DEPENDENCIES`). Those dependent package bodies (most notably `REPORT_PKG` body, which reads `c_tuition_per_credit`, as well as `REG_UTIL_PKG` body and `REGISTRAR_PKG` body) would need to be recompiled (either automatically by Oracle on next call or explicitly via `ALTER PACKAGE ... COMPILE BODY`).

### Question 2 (Phase 3): When does the initialization section run, and what did you observe on a second call in the same session vs. a new session?
The package initialization section (`BEGIN ... END registrar_pkg;`) runs **once per database session**, automatically at the moment the session first references any public element of `registrar_pkg`.  
- **First call in session (`04_registrar_pkg.sql`):** `registrar_pkg loaded for Fall 2024` was printed before the enrollment result, and `g_session_start` was set to `SYSTIMESTAMP`.  
- **Second call in the same session:** Calling `registrar_pkg.enroll_student(1001, 'CS101', v_msg)` did **not** print `registrar_pkg loaded for Fall 2024` again, and the session counter incremented (`Enrolled 1, Rejected 1`), proving the state persisted.  
- **Call in a brand-new SQL\*Plus session:** Calling `registrar_pkg.print_session_summary` immediately printed `registrar_pkg loaded for Fall 2024` again with a new `g_session_start` timestamp and all counters initialized to `0`.

### Question 3 (Phase 5.1): After `ROLLBACK`, why did the session summary counters not go back to their earlier values?
After running `ROLLBACK` in `06_integration_test.sql` (before calling `reset_session`), `registrar_pkg.print_session_summary` still displayed:  
`Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1`.  
Database transactions (`COMMIT` / `ROLLBACK`) govern changes to database tables (`ENROLLMENTS`, `STUDENTS`, `REGISTRAR_LOG`), which were confirmed back to `75` and `0` rows respectively. In contrast, PL/SQL package variables live in the session's private memory (PGA/UGA) and are **non-transactional**, so `ROLLBACK` does not revert them; only `registrar_pkg.reset_session` or ending the session clears them.

### Question 4 (Phase 5.2): Why does changing a package body not force callers to be recompiled, while changing its specification can?
Oracle separates a package's **interface** (specification) from its **implementation** (body) in the data dictionary dependency graph (`USER_DEPENDENCIES`). Calling packages and external PL/SQL blocks depend on the **package specification** (`PACKAGE`), not the `PACKAGE BODY`. When `ALTER PACKAGE registrar_pkg COMPILE BODY` runs or internal body logic changes without altering the specification, the public signatures remain identical, so dependent objects stay `VALID`. Conversely, altering a package specification changes the public contract (constants, signatures, parameter modes/types), forcing Oracle to mark dependent objects `INVALID` so they recompile against the updated interface.

---

## 6. Challenges Faced and Lessons Learned

1. **Package Constants Cannot Be Referenced Directly in SQL `SELECT` Statements (`ORA-06553: PLS-221`):**  
   In Phase 2 (`03_reg_util_pkg.sql`), attempting to pass `reg_constants_pkg.c_tuition_per_credit` directly inside the verification `SELECT` query raised `PLS-221` because Oracle's SQL engine (in 21c) cannot resolve PL/SQL package constants directly in SQL statements—only package functions (like `report_pkg.tuition_for_student`) or PL/SQL blocks can read them.
2. **Idempotent Setup and Retirement Scripts:**  
   In `01_setup_and_baseline.sql` and `07_package_management.sql`, checking `USER_TABLES`, `USER_SEQUENCES`, and `USER_OBJECTS` with dynamic SQL (`EXECUTE IMMEDIATE`) ensured the entire `01`-`07` suite runs cleanly both on the existing Assignment 4 schema and on a freshly installed database.
3. **Encapsulation Verified by Compiler (`PLS-00302`):**  
   Attempting to call `registrar_pkg.can_enroll` from outside the package produced `PLS-00302: component 'CAN_ENROLL' must be declared`, confirming internal business rules and logging cannot be invoked directly.
