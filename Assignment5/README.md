# Assignment 5: Registrar Module 2.0 – PL/SQL Packages

* **Student Name:** Izere Umwali Christa
* **Student ID:** 28285
* **Course:** INSY 8311 – Database Development with PL/SQL
* **Database Environment:** Oracle XEPDB1 (`lecturer` schema)
* **Branch:** `28285_izere_umwali_christa_assignment5`

---

## Project Overview

In this project, I reorganized my standalone Assignment 4 Registrar functions and procedures into four structured PL/SQL packages under `Assignment5/`. Moving the module into packages allowed me to centralize fixed business rules, hide internal validation and logging routines from direct external calls, support overloaded subprograms for course IDs and course codes, and track session statistics in memory without adding extra database tables.

### Folder Structure and Execution Order

Run the scripts in numerical order on a clean schema:

1. `01_setup_and_baseline.sql` – Ensures `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` exist and captures baseline SQL queries for tuition, Computer Science grade distribution, and existing standalone objects.
2. `02_reg_constants_pkg.sql` – Creates the `reg_constants_pkg` specification containing all fixed business rule constants (`c_...`).
3. `03_reg_util_pkg.sql` – Creates `reg_util_pkg` (specification and body) with read-only helper functions and overloaded lookups, plus a proof `SELECT` query.
4. `04_registrar_pkg.sql` – Creates `registrar_pkg` (specification and body) with private helpers, enrollment and scoring procedures, session state variables, and an initialization block.
5. `05_report_pkg.sql` – Creates `report_pkg` (specification and body) for student transcripts, course rosters, department summaries, and tuition reports.
6. `06_integration_test.sql` – Tests enrollment overloads, score rounding/validation, GPA recalculation, session summary/reset, reports, and transaction `ROLLBACK`.
7. `07_package_management.sql` – Checks `USER_OBJECTS` and `USER_DEPENDENCIES` and explicitly compiles package specifications and bodies in dependency order.

---

## How the Four Packages Depend on Each Other

* **`reg_constants_pkg`** sits at the base and does not depend on any of the other three packages. It only holds constant values like grade boundaries, score limits, GPA rules, tuition per credit, status names, and log action names.
* **`reg_util_pkg`** depends on `reg_constants_pkg` so its helper functions (`letter_grade`, `round_score`, and `format_rwf`) use the shared constants instead of hardcoded numbers. It does not depend on `registrar_pkg` or `report_pkg`.
* **`registrar_pkg`** depends on both `reg_constants_pkg` and `reg_util_pkg`. Inside its body, `can_enroll`, `enroll_student`, `record_score`, and `recalculate_gpa` read constants from `reg_constants_pkg` and call helper functions from `reg_util_pkg` (such as `seats_left`, `student_name`, `round_score`, and `letter_grade`).
* **`report_pkg`** depends on `reg_constants_pkg` and `reg_util_pkg` as well. Its reporting routines use constants like `c_status_active`, `c_max_gpa`, `c_gpa_divisor`, and `c_tuition_per_credit` from `reg_constants_pkg`, and call functions like `student_name`, `seats_left`, `round_score`, `letter_grade`, and `format_rwf` from `reg_util_pkg`. It does not depend on `registrar_pkg`.

---

## Public vs. Private Elements and Design Justification

### 1. `reg_constants_pkg`
* **Public Elements:** `c_grade_a_min`, `c_grade_b_min`, `c_grade_c_min`, `c_grade_d_min`, `c_pass_mark`, `c_min_score`, `c_max_score`, `c_score_step`, `c_gpa_divisor`, `c_max_gpa`, `c_min_gpa_500`, `c_level_500_min`, `c_tuition_per_credit`, `c_status_active`, `c_log_enroll`, `c_log_enroll_rejected`, `c_log_score`, `c_log_score_rejected`, and `c_log_gpa_update`.
* **Private Elements:** None (specification only).
* **Why:** Every other package and test script needs access to these constants so that no magic numbers or hardcoded status strings are repeated across the codebase.

### 2. `reg_util_pkg`
* **Public Elements:** `letter_grade`, `round_score`, `student_name` (overloaded by `p_student_id` and by `p_first_name, p_last_name`), `seats_left` (overloaded by `p_course_id` and by `p_course_code`), and `format_rwf`.
* **Private Elements:** None.
* **Why:** All of these functions are read-only helpers designed to be called both by other packages (`registrar_pkg`, `report_pkg`) and directly inside SQL `SELECT` queries.

### 3. `registrar_pkg`
* **Public Elements:** `enroll_student` (2 overloaded versions: by `p_course_id` and by `p_course_code`), `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session`.
* **Private Elements:**
  * `can_enroll(p_student_id, p_course_id)` – Hidden in the body so callers cannot bypass `enroll_student` or run partial rule checks outside the official enrollment workflow.
  * `log_action(...)` – Hidden in the body so external callers cannot insert fake or unvalidated audit rows directly into `REGISTRAR_LOG`.
  * Session state variables (`g_start_time`, `g_current_semester`, `g_enrolled_cnt`, `g_rejected_cnt`, `g_scores_saved_cnt`, `g_scores_rejected_cnt`, `g_gpa_updates_cnt`) – Kept private so external callers cannot manually tamper with session counters; they can only read them via `print_session_summary` or clear them via `reset_session`.

### 4. `report_pkg`
* **Public Elements:** `student_transcript`, `course_roster`, `department_summary`, and `tuition_report`.
* **Private Elements:** None.
* **Why:** Each reporting procedure is part of the public interface used by staff and test scripts to generate formatted output.

---

## Answers to README Questions (Phases 1, 3, and 5)

### Question 1 (Phase 1 – `reg_constants_pkg`)
**Why does this package have no body, and what would have to be recompiled if the tuition rate changed next year?**
* **Why it has no body:** `reg_constants_pkg` only declares public `CONSTANT` values in its specification. Because there are no procedures, functions, private variables, or initialization blocks to implement, Oracle does not need a package body.
* **What gets recompiled if the tuition rate changes:** If `c_tuition_per_credit` is changed from `150000` to a new rate next year, `reg_constants_pkg` itself must be recompiled because its specification changed. Any dependent package bodies that reference `reg_constants_pkg` (`reg_util_pkg`, `registrar_pkg`, and `report_pkg`) become marked `INVALID` and must be recompiled (either explicitly with `ALTER PACKAGE ... COMPILE BODY` or automatically by Oracle on their next execution).

### Question 2 (Phase 3 – `registrar_pkg` Initialization)
**When does the initialization section run, and what did you observe when you called the package a second time in the same session and then again in a new session?**
* **When it runs:** The initialization section at the bottom of the `registrar_pkg` body runs automatically **once per database session**, the very first time any element in `registrar_pkg` is referenced in that session.
* **Second call in the same session:** When I called `registrar_pkg` a second time in the same SQL Developer session, the initialization block did **not** run again—it did not reprint `registrar_pkg loaded for Fall 2024`, and the session counters kept accumulating from the earlier calls.
* **Call in a new session:** When I opened a fresh database session and referenced `registrar_pkg`, Oracle initialized a brand-new package state for that session, ran the initialization section again, printed `registrar_pkg loaded for Fall 2024`, recorded a new `g_start_time`, and started all counters at `0`.

### Question 3 (Phase 5 – `ROLLBACK` vs. Session State)
**After the `ROLLBACK`, run `print_session_summary` again (before `reset_session`). Explain why the counters did or did not go back to their earlier values.**
* After running `ROLLBACK` in `06_integration_test.sql`, the database table changes were undone (`ENROLLMENTS` returned to `71` rows and `REGISTRAR_LOG` returned to `68` rows), **but the session counters in `print_session_summary` did NOT go back to their earlier values**.
* **Why:** `ROLLBACK` only undoes uncommitted SQL DML changes (`INSERT`, `UPDATE`, `DELETE`) in database tables. PL/SQL package variables (`g_enrolled_cnt`, `g_rejected_cnt`, `g_scores_saved_cnt`, etc.) live in session memory (UGA/PGA), not inside transactional database tables, so Oracle does not roll them back when a transaction rolls back. They only reset when `registrar_pkg.reset_session` is called or when the session ends.

### Question 4 (Phase 5 – Specification vs. Body Recompilation)
**Explain why changing a package body does not force the objects that call the package to be recompiled, while changing its specification can.**
* Dependent objects only depend on a package's **specification** (its public contract: routine names, parameter names, types, modes, and public constants), not on the internal implementation inside the **body**.
* If I edit and recompile only a **package body** without changing the specification, the public interface stays identical, so calling packages and procedures remain `VALID` and do not need recompilation.
* However, if I modify and recompile a **package specification**, the public contract may have changed, so Oracle marks all dependent objects `INVALID` and requires them to be recompiled against the updated specification.

---

## Challenges Faced and Lessons Learned

### Challenges Faced
* **Substitution Variable Prompts in SQL Developer (`&`):** When running `06_integration_test.sql`, an ampersand (`&`) inside a comment/string triggered SQL Developer's *Enter Substitution Variable* pop-up (`Enter value for Course:`). Adding `SET DEFINE OFF;` at the top of the test and management scripts solved this so the scripts run cleanly without manual prompts.
* **Forward Declarations in `registrar_pkg` Body:** Because `enroll_student` called `can_enroll` and `log_action` before their full implementations appeared in the body, I initially hit a compilation error (`PLS-00305` / undeclared identifier). Adding clean forward declarations for the two private routines at the top of the package body resolved the issue.
* **Testing Without Polluting Baseline Data:** Designing `06_integration_test.sql` so that `registrar_pkg` never calls `COMMIT` internally (Rule R9) required careful verification that `ROLLBACK` restored both `ENROLLMENTS` (`71` rows) and `REGISTRAR_LOG` (`68` rows) to their exact starting counts.

### Lessons Learned
* **Centralizing Constants Saves Maintenance Effort:** Putting all thresholds, rates, and status strings in `reg_constants_pkg` eliminates duplicate hardcoded values across packages.
* **Encapsulation Protects Business Rules:** Keeping `can_enroll`, `log_action`, and the session counters private in `registrar_pkg` guarantees that every enrollment or score update passes through validation and logging.
* **Understanding Package State vs. Transactions:** Seeing that `ROLLBACK` reverts table rows (`ENROLLMENTS` and `REGISTRAR_LOG`) while leaving package session counters intact made the difference between database transaction state and PL/SQL session memory very clear.