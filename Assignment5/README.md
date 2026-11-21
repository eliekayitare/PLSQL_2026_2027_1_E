# Assignment 5: Registrar Module 2.0 – Packages

- **Student Name:** Daddy Muhire
- **Student ID:** `29637`
- **Git Branch:** `29637_daddy_muhire_assignment5`
- **Repository:** `https://github.com/eliekayitare/PLSQL_2026_2027_1_E.git`
- **Target Database:** Oracle (`XEPDB1`, `LECTURER` schema)

## Overview

Assignment 5 refactors the standalone registrar functions and procedures into a modular, maintainable PL/SQL package architecture (**Registrar Module 2.0**) with centralized constants, overloaded utility and registration routines, session state tracking, audit logging, tuition/transcript/course reporting, integration testing, and retirement of obsolete standalone objects.

## Repository & Script Structure

All assignment scripts live in the `Assignment5/` directory:

1. **`01_setup_and_baseline.sql` (Phase 0 – Setup & SQL Baseline)**
   - Ensures `REGISTRAR_LOG_SEQ` and `REGISTRAR_LOG` exist with action check constraints (`ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, `GPA_UPDATE`).
   - Runs baseline queries for student tuition (`1001`–`1010`), Computer Science (`CS%`) grade distributions, and existing standalone functions/procedures.

2. **`02_reg_constants_pkg.sql` (Phase 1 – `REG_CONSTANTS_PKG` Specification)**
   - Centralizes grade cutoffs (`A`–`D`, pass mark), score bounds (`0`–`100`) and rounding step (`0.5`), GPA rules (`25` divisor, `4` max GPA, `3.0` minimum GPA for 500-level courses), tuition rate (`150000` RWF per credit), active status (`Active`), and log action constants.

3. **`03_reg_util_pkg.sql` (Phase 2 – `REG_UTIL_PKG` Specification & Body)**
   - Implements `letter_grade`, `round_score`, overloaded `student_name` (by `student_id` or `(first_name, last_name)`), overloaded `seats_left` (by `course_id` or `course_code` using `COURSES.MAX_CAPACITY`), and `format_rwf`.

4. **`04_registrar_pkg.sql` (Phase 3 – `REGISTRAR_PKG` Specification & Body)**
   - Encapsulates private helpers (`can_enroll`, `log_action`) and session state (`g_session_start`, `g_current_semester`, enrollment/rejection/score/GPA counters) with package initialization.
   - Exposes overloaded `enroll_student` (by `course_id` or `course_code`), `record_score` (writing `SCORE` and `GRADE` on `ENROLLMENTS`), `recalculate_gpa`, `print_session_summary`, and `reset_session`.

5. **`05_report_pkg.sql` (Phase 4 – `REPORT_PKG` Specification & Body)**
   - Provides `tuition_for_credits`, `tuition_for_student`, `student_transcript`, and `course_report` (with optional department filter).

6. **`06_integration_test.sql` (Phase 5.1 – Integration Tests)**
   - Exercises valid and rejected enrollments (500-level GPA check, non-active student, full course, unknown course), overloaded `seats_left`, `record_score` rounding and range validation, `recalculate_gpa`, tuition formatting, session summary/reset, and transactional `ROLLBACK` cleanup.

7. **`07_package_management.sql` (Phase 5.2 – Package Management & Standalone Cleanup)**
   - Verifies compilation status and source line counts for `REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`.
   - Inspects package dependencies, recompiles `REGISTRAR_PKG` body, checks dependencies on retired standalone routines, drops the 12 standalone registrar routines (`FN_CAN_ENROLL`, `FN_LETTER_GRADE`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`, `FN_STUDENT_NAME`, `PR_COURSE_REPORT`, `PR_ENROLL_STUDENT`, `PR_LOG_ACTION`, `PR_RECALCULATE_ALL_GPAS`, `PR_RECALCULATE_GPA`, `PR_RECORD_SCORE`, `PR_ROUND_SCORE`), and verifies final object statuses.

## Execution Order

Run the scripts in sequence in Oracle SQL Developer or SQL*Plus (`XEPDB1`):

1. `01_setup_and_baseline.sql`
2. `02_reg_constants_pkg.sql`
3. `03_reg_util_pkg.sql`
4. `04_registrar_pkg.sql`
5. `05_report_pkg.sql`
6. `06_integration_test.sql`
7. `07_package_management.sql`