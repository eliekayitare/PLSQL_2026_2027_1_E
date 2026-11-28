# INSY 8311 — Assignment 5: Registrar Module 2.0 (Packages)

- **Student:** Isano Manyovu Prince Julien
- **Student ID:** 29762
- **Course:** INSY 8311 — Database Development with PL/SQL (AUCA)
- **Git Branch:** `29762_isano_manyovu_assignment5`

---## Package Dependencies

Describe how the packages depend on each other in execution and compilation order:

- **`reg_constants_pkg`** has no package dependencies and holds all fixed rule values (`c_*`) so no rules or rates are hardcoded elsewhere.
- **`reg_util_pkg`** depends on `reg_constants_pkg` for grade boundaries, score limits/rounding step, and currency formatting constants.
- **`registrar_pkg`** depends on `reg_constants_pkg` and `reg_util_pkg` to enforce eligibility rules (`R1`–`R4`), round scores (`R5`), compute grades (`R6`), calculate GPA (`R7`), log actions (`R8`), maintain session counters, and respect caller transaction control (`R9`).
- **`report_pkg`** depends on `reg_constants_pkg` and `reg_util_pkg` (and reads `STUDENTS`, `COURSES`, `ENROLLMENTS`) to compute tuition (`R10`), format RWF amounts, print transcripts, and generate course grade distributions.


## Public vs. Private Elements & Rationale

### Public Elements (Package Specifications)
- **`reg_constants_pkg`:** Exposes `c_*` constants for grade thresholds, pass mark, score bounds/step, GPA divisor/cap, 500-level GPA minimum, tuition rate per credit (`150,000`), `'Active'` status, and the five log action names.
- **`reg_util_pkg`:** Exposes `letter_grade`, `round_score`, overloaded `student_name` (by `p_student_id` vs. `p_first_name` and `p_last_name`), overloaded `seats_left` (by `p_course_id` vs. `p_course_code`), and `format_rwf`—all pure functions safe to call inside SQL `SELECT` statements.
- **`registrar_pkg`:** Exposes overloaded `enroll_student` (by `p_course_id` or `p_course_code`), `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session`.
- **`report_pkg`:** Exposes `tuition_for_student`, `tuition_for_credits`, `student_transcript`, and `course_report`.

### Private Elements (Package Bodies Only) & Why They Are Hidden
- **`can_enroll` (in `registrar_pkg` body):** Kept private so callers cannot bypass ordered eligibility checks (`STUDENT NOT FOUND`, `STUDENT NOT ACTIVE`, `COURSE NOT FOUND`, `ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`).
- **`log_action` (in `registrar_pkg` body):** Kept private so audit rows in `REGISTRAR_LOG` are written consistently by package workflows rather than called arbitrarily from outside.
- **Session state variables and initialization state (in `registrar_pkg` body):** Kept private so session counters (`enrolled`, `rejected`, `scores saved`, `scores rejected`, `GPA updates`), session start timestamp, and current semester cannot be tampered with directly from outside the package.
- **Helper routines / internal cursors:** Kept private inside their respective package bodies to encapsulate implementation details and keep public interfaces clean.

---

- **Phase 2 — `reg_util_pkg` Shared Functions and Overloading (15 pts):** Query-safe utility package (`03_reg_util_pkg.sql`) with `letter_grade`, `round_score`, overloaded `student_name` (by ID vs. trimmed proper-case first/last name), overloaded `seats_left` (by course ID vs. course code calling the ID version), and `format_rwf`, verified with a single `SELECT` query and an overloading resolution comment.

-- ===========================================
-- SECTION : README.md — Phase 3.2 Notes
-- Purpose : Documentation for private routines (can_enroll, log_action)
--           and single-source enroll_student delegation
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 3.2: Private Routines & Single-Source Enrollment Logic

- **Private `can_enroll(p_student_id, p_course_id)`:** Defined only inside the `registrar_pkg` body so external callers cannot bypass eligibility rules, returning `'OK'` or the first failing condition in strict order: `'STUDENT NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'COURSE NOT FOUND'`, `'ALREADY ENROLLED'`, `'COURSE FULL'` (using `reg_util_pkg.seats_left`), and `'GPA TOO LOW'` (comparing against `reg_constants_pkg.c_min_gpa_500`).
- **Private `log_action`:** Defined only inside the `registrar_pkg` body to insert audit entries into `REGISTRAR_LOG` via `REGISTRAR_LOG_SEQ` without issuing `COMMIT` or `ROLLBACK` (Rule R9).
- **Overload delegation (`enroll_student` by `p_course_code`):** Looks up `course_id` for the given course code (returning `'Rejected: COURSE NOT FOUND'` and logging the rejection if missing) and delegates to `enroll_student(p_student_id, p_course_id, p_message)` so enrollment insertion, messaging, and counter updates exist in one place.

-- ===========================================
-- SECTION : README.md — Phase 3.3 Notes
-- Purpose : Documentation for public procedures (enroll_student,
--           record_score, recalculate_gpa) using shared packages
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 3.3: Public Procedures & Shared Package Integration

- **`enroll_student` (by `p_course_id` and `p_course_code`):** Validates eligibility via private `can_enroll`, inserts `'Active'` rows (`reg_constants_pkg.c_status_active`) into `ENROLLMENTS`, formats student names with `reg_util_pkg.student_name`, returns `'Enrolled: [name] in [course code] ([semester])'` or `'Rejected: [reason]'`, logs to `REGISTRAR_LOG` via `log_action`, and updates session counters without `COMMIT` or `ROLLBACK` (Rule R9).
- **`record_score`:** Validates score bounds (`reg_constants_pkg.c_min_score` to `reg_constants_pkg.c_max_score`), rounds with `reg_util_pkg.round_score`, derives the letter grade with `reg_util_pkg.letter_grade`, updates `score` on `ENROLLMENTS`, returns `'Score saved: 87.5 (B)'` or `'Rejected: [reason]'`, logs the outcome, and updates score counters without `COMMIT` or `ROLLBACK`.
- **`recalculate_gpa`:** Computes average score over graded enrollments, divides by `reg_constants_pkg.c_gpa_divisor` capped at `reg_constants_pkg.c_max_gpa`, updates `gpa` on `STUDENTS`, returns `p_old_gpa` and `p_new_gpa`, logs the GPA update, and increments the GPA counter without `COMMIT` or `ROLLBACK`.

-- ===========================================
-- SECTION : README.md — Phase 3.4 Notes
-- Purpose : Documentation for session state variables, session
--           management routines, and package initialization
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 3.4: Session State & Package Initialization

- **Private Session Counters & State:** Tracks per-session counts for students enrolled (`g_enrolled_cnt`), enrollments rejected (`g_rejected_cnt`), scores saved (`g_scores_saved_cnt`), scores rejected (`g_scores_rej_cnt`), and GPAs updated (`g_gpa_updates_cnt`), along with `g_session_start` and `g_current_semester`, without exposing them in the package specification or issuing `COMMIT`/`ROLLBACK` (Rule R9).
- **Counter Updates:** Each public procedure (`enroll_student`, `record_score`, and `recalculate_gpa`) increments the corresponding counter on success or rejection.
- **`print_session_summary` & `reset_session`:** `print_session_summary` outputs the session start timestamp, semester, and all five counter totals via `DBMS_OUTPUT`, while `reset_session` resets the five counters back to `0`.
- **Initialization Section:** Runs once on first package reference in a session to record `SYSTIMESTAMP` into `g_session_start`, set `g_current_semester` (used in enrollment confirmation messages), and print `'registrar_pkg loaded for [semester]'`.


-- ===========================================
-- SECTION : README.md — Question 2
-- Purpose : Explains package initialization execution timing and
--           session state behavior across repeated calls and new sessions
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### README Question 2: Package Initialization & Session State Behavior

- **When the initialization section runs:** Oracle executes a package's initialization block (`BEGIN ... END pkg_name;`) **once per session**, on the **first time** that session references any public item (procedure, function, variable, or constant) in the package. For `registrar_pkg`, that first call sets `g_session_start := SYSTIMESTAMP`, initializes `g_current_semester`, and prints `'registrar_pkg loaded for [semester]'`.
- **Second call in the same session:** The initialization block does **not** run again, so `'registrar_pkg loaded for [semester]'` is not printed a second time and `g_session_start` remains unchanged. Meanwhile, private session state persists for the rest of that session: counters (`g_enrolled_cnt`, `g_rejected_cnt`, `g_scores_saved_cnt`, `g_scores_rej_cnt`, `g_gpa_updates_cnt`) keep their accumulated values across calls until `registrar_pkg.reset_session` resets them to `0` (or the session ends).
- **Call in a new session:** Because package state and initialization are per-session, the first call to `registrar_pkg` in a brand-new database session triggers the initialization section once again—capturing a fresh `g_session_start` timestamp, printing `'registrar_pkg loaded for [semester]'`, and starting all session counters at `0` (independent of any uncommitted or committed activity in the earlier session).

-- ===========================================
-- SECTION : README.md — Phase 4.1 Notes
-- Purpose : Documentation for report_pkg tuition functions
--           (tuition_for_credits, tuition_for_student) and
--           Phase 0 baseline comparison
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 4.1: Tuition Functions & Baseline Comparison

- **`tuition_for_credits(p_credits)`:** Calculates tuition by multiplying `NVL(p_credits, 0)` by `reg_constants_pkg.c_tuition_per_credit` (Rule R10), keeping the credit-to-tuition rate centralized in one place.
- **`tuition_for_student(p_student_id)`:** Verifies the student exists in `STUDENTS` (returning `NULL` if absent), sums `c.credits` across `'Active'` enrollments (`reg_constants_pkg.c_status_active`) in `ENROLLMENTS` joined to `COURSES`, and delegates the final calculation to `tuition_for_credits`.
- **SQL & Phase 0 Baseline Comparison:** Calling `report_pkg.tuition_for_student` inside a `SELECT` against `STUDENTS`, `ENROLLMENTS`, and `COURSES` matches the Phase 0 baseline tuition (`diff_rwf = 0`) for active enrolled credits, while noting that plain SQL cannot reference a PL/SQL package constant directly (such as `reg_constants_pkg.c_tuition_per_credit`) and that filtering `1001`–`1010` returns zero rows if those IDs are not present in the current dataset.


-- ===========================================
-- SECTION : README.md — Phase 4.2 Notes
-- Purpose : Documentation for report_pkg.student_transcript
--           cursor reporting, grading display, and RWF summary
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 4.2: Student Transcript Reporting (`student_transcript`)

- **Cursor `FOR` Loop & Output Format:** Iterates through a student's enrollments joined to `COURSES` and prints one line per course showing `course_code`, `course_name`, `credits`, formatted score or `'Not graded'`, and derived letter grade (`reg_util_pkg.letter_grade`).
- **Summary Block:** Prints the student's `GPA`, active `Total Credits`, and `Tuition` formatted via `reg_util_pkg.format_rwf` (using `tuition_for_credits` under Rule R10), without issuing `COMMIT` or `ROLLBACK` (Rule R9).


-- ===========================================
-- SECTION : README.md — Phase 4.3 Notes
-- Purpose : Documentation for report_pkg.course_report
--           explicit/parameterized cursors, seats left, and
--           Phase 0.4.3 grade distribution agreement
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 4.3: Course Report (`course_report`)

- **Explicit Outer & Parameterized Inner Cursors:** Uses an explicit cursor (`c_courses(cp_dept VARCHAR2)`) with `OPEN`, `FETCH`, and `CLOSE` over `COURSES` (filtering by `p_department` when provided, or returning all departments when `p_department IS NULL`), paired with a parameterized inner cursor (`c_enrollments(cp_course_id NUMBER)`) over `ENROLLMENTS` for each course.
- **Capacity & Grade Distribution:** Computes remaining seats per course via `reg_util_pkg.seats_left` (without referencing a `max_capacity` column on `COURSES`) and classifies enrollment scores into letter grades (`A`, `B`, `C`, `D`, `F`, plus ungraded counts) using `reg_util_pkg.letter_grade`, aligning the `Computer Science` output with the Phase 0.4.3 grade distribution query while adhering to Rule R9 (no `COMMIT` or `ROLLBACK`).

-- ===========================================
-- SECTION : README.md — Question 3 (Post-ROLLBACK Session State)
-- Purpose : Explains why package session counters do not reset on
--           ROLLBACK and how autonomous-transaction logging behaves
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### README Question 3: Session Counters After `ROLLBACK`

When `registrar_pkg.print_session_summary` is called after `ROLLBACK` (and before `registrar_pkg.reset_session`), the session counters **do not** go back to their earlier values—they keep the counts accumulated during the test run (`Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1`):

- **PL/SQL Package State Lives in PGA Memory, Not Undo:** Package-level variables in `registrar_pkg` are stored in the session's Program Global Area (PGA) memory rather than in database tables. A `ROLLBACK` undoes uncommitted DML changes on tables (`ENROLLMENTS`, `STUDENTS`, `COURSES`) using undo data, but it does **not** roll back or restore PL/SQL package variables in memory.
- **Explicit Reset Required:** Because package variables persist for the lifetime of the session until explicitly modified or reinitialized, `registrar_pkg.reset_session` is required to zero out the counters.
- **Contrast with `REGISTRAR_LOG` (Autonomous Transaction):** Rows inserted by `log_action` under an `AUTONOMOUS_TRANSACTION` (Rule R9) are committed independently within their own transaction scope, so they also persist after the main transaction's `ROLLBACK`—which is why `REGISTRAR_LOG` still retains its committed log rows even after `ENROLLMENTS` returns to 75 rows.

-- ===========================================
-- SECTION : README.md — Phase 5.2 Notes
-- Purpose : Documentation for 07_package_management.sql DBA
--           checks, recompilation, and Assignment 4 retirement
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### Phase 5.2: DBA Package Management & Legacy Retirement (`07_package_management.sql`)

- **Package Inventory & Line Counts:** Queries `USER_OBJECTS` joined to `USER_SOURCE` for the four Assignment 5 packages (`REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`) across both `PACKAGE` and `PACKAGE BODY` objects to verify compilation `STATUS` and source line counts.
- **Dependency Audit & Body Recompilation:** Inspects `USER_DEPENDENCIES` for packages referencing `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`, recompiles `REGISTRAR_PKG` body using `ALTER PACKAGE registrar_pkg COMPILE BODY`, and confirms its `STATUS` remains `VALID`.
- **Safe Retirement of Assignment 4 Standalone Routines:** Checks `USER_DEPENDENCIES` to confirm no package depends on the older standalone Assignment 4 functions/procedures before dropping them, then re-lists `USER_OBJECTS` to verify the cleaned schema state.

-- ===========================================
-- SECTION : README.md — Question 4 (Package Spec vs. Body Dependencies)
-- Purpose : Explains why modifying a package body preserves dependent
--           object validity whereas modifying a package specification
--           can invalidate dependent objects and require recompilation
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================

### README Question 4: Package Body vs. Package Specification Changes

In Oracle PL/SQL, callers (such as other packages, procedures, functions, views, or triggers) depend on the **public interface** declared in a package **specification**, not on the internal implementation inside the **package body**:

- **Why Changing a Package Body Does Not Force Recompilation:** The package body holds private variables, internal helpers, SQL queries, and procedural implementations. As long as the package specification is not altered, external callers' signatures, parameter types, return types, and public constant/variable definitions remain unchanged, so dependent objects stay `VALID` and do not need recompilation when the body is recompiled (`ALTER PACKAGE ... COMPILE BODY`).
- **Why Changing a Package Specification Can Force Recompilation:** The specification defines the contract exposed to callers. Adding, removing, or renaming public routines/variables, changing parameter lists or types, or altering the specification itself can invalidate dependent objects recorded in `USER_DEPENDENCIES` (marking their `STATUS` as `INVALID`), requiring Oracle to recompile them on next use or via explicit recompilation (`ALTER ... COMPILE`).

