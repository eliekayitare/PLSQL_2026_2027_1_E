# PL/SQL Assignment 5: The AUCA Registrar Packages Module

**Student Name:** RWANGABWOBA Igiraneza Marie Paul

**Student ID:** 28210

**Branch:** 28210_Rwangabwoba_Igiraneza_Marie_Paul_assignment5

## Steps to Run the Project

1. Open Oracle SQL Developer and connect to the XEPDB1 database as the `lecturer` user.

2. Open the files in the exact numbered order (from `01_setup_and_baseline.sql` to `07_package_management.sql`).

3. For each file, make sure no partial text is selected and press **F5** (Run Script) or click the "Run Script" notepad icon to compile and execute.

4. Check the "Script Output" tab at the bottom (with `DBMS_OUTPUT` enabled) to see the compilation and `DBMS_OUTPUT` results.

5. Note: The integration test script (`06_integration_test.sql`) ends with a `ROLLBACK`, so you can run it repeatedly without permanently altering test enrollment or log rows.

## How the Module is Organised

The project is broken down into 7 separate SQL scripts to keep the packages and checks organized:

* **`01_setup_and_baseline.sql`**: Recreates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` and runs the Phase 0 baseline queries.

* **`02_reg_constants_pkg.sql`**: Contains the `reg_constants_pkg` specification with shared constants for statuses, grade thresholds, GPA rules, and tuition rates.

* **`03_reg_util_pkg.sql`**: Contains the `reg_util_pkg` specification and body with helper and overloaded functions (`letter_grade`, `round_score`, `is_500_level`, `student_name`, `seats_left`, `format_rwf`).

* **`04_registrar_pkg.sql`**: Contains the `registrar_pkg` specification and body for enrollment, score recording, GPA recalculation, session counters, logging, and package initialization.

* **`05_report_pkg.sql`**: Contains the `report_pkg` specification and body for student transcripts, course rosters, department summaries, and tuition reports.

* **`06_integration_test.sql`**: Runs end-to-end tests across packages inside a single transaction, checks session reset, and rolls back test changes.

* **`07_package_management.sql`**: Checks object status and dependencies in the data dictionary and recompiles package specifications and bodies in order.

## Design Decisions

* **Grouping logic into focused packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`):** Separating constants, utility functions, state/DML operations, and read-only reports makes each package easier to maintain and compile in dependency order.

* **No COMMIT/ROLLBACK inside packages:** None of the package procedures or functions issue `COMMIT` or `ROLLBACK`, leaving transaction control (`ROLLBACK` or `COMMIT`) to the calling block or script.

* **Package state and initialization (`registrar_pkg`):** Session counters (`g_enrolled_cnt`, `g_rejected_cnt`, `g_scores_saved_cnt`, `g_scores_rejected_cnt`, `g_gpa_updates_cnt`), `g_start_time`, and `g_current_semester` are initialized once when the package is first loaded and can be inspected or reset during a session.

## Phase 0 vs Phase 4 Comparison

In Phase 0, the baseline queries checked stored vs. calculated GPA mismatches, course capacity limits (`max_students`), and name/email formatting (returning `[X]` rows for GPA check, `[Y]` rows for capacity check, and `[Z]` rows for formatting check).
When I ran `registrar_pkg` and `report_pkg` in Phases 3–4, `[describe what matched or differed compared to your Phase 0 baseline and explain why in your own words]`.

## Lessons Learned

* I learned how to structure package specifications and bodies in dependency order so helper packages compile cleanly before dependent packages and reports.

* I learned how function and procedure overloading works in PL/SQL (such as `student_name` and `seats_left` in `reg_util_pkg`, and `enroll_student` in `registrar_pkg`).

* I learned how package-level variables persist across calls within a session and how `reset_session` clears session counters without affecting stored table data.

## Challenges Faced

* **Compilation order and missing package components:** When compiling `report_pkg` or running test blocks before the updated `reg_util_pkg` specification and body were compiled, PL/SQL reported missing components (`PLS-00302`) or invalid package body errors (`ORA-04063`).

* **The Solution:** Compiling `reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, and `report_pkg` in order with `F5`—and verifying `USER_OBJECTS` and `USER_DEPENDENCIES` in `07_package_management.sql`—resolved the dependency errors.

* **Test IDs and data differences in the schema:** `[Note any differences you saw when testing with specific student/course/enrollment IDs in your schema and how you handled them.]`