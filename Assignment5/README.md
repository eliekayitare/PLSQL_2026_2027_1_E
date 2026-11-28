# Registrar Module 2.0 — PL/SQL Assignment 5

- **Author:** Shema Cedric || ID: 29545 (Group E)
- **Platform:** Oracle Database / Oracle SQL Developer (PL/SQL)

## Overview

This project implements a modular PL/SQL registrar and reporting system built across four database packages alongside audit logging and baseline reporting queries. It refactors standalone procedures and business rules into cohesive packages featuring:

- Centralized constants and business rules
- Overloaded functions and procedures
- Private validation and audit helpers
- Session state tracking and initialization logic
- Transcript, tuition, and course reporting

## Repository Structure (`Assignment5/`)

| File | Phase | Description |
| :--- | :--- | :--- |
| `01_setup_and_baseline.sql` | Phase 0 | Audit table/sequence creation and baseline queries |
| `02_reg_constants_pkg.sql` | Phase 1 | Centralized grading, GPA, tuition, and audit constants |
| `03_reg_util_pkg.sql` | Phase 2 | Shared utility functions, formatting, and overloaded lookups |
| `04_registrar_pkg.sql` | Phase 3 | Core enrollment, scoring, GPA workflows, and session state |
| `05_report_pkg.sql` | Phase 4 | Tuition calculations and transcript/course console reports |
| `06_integration_test.sql` | Phase 5 | End-to-end integration tests with `ROLLBACK` verification |
| `07_package_management.sql` | Phase 5 | Compilation, dependency inspection, and legacy object review |

## Architecture & Phases

### Phase 0: Setup and SQL Baseline (`01_setup_and_baseline.sql`)
- **Audit Table & Sequence:** Creates `REGISTRAR_LOG` (with a `CHECK` constraint enforcing `ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, and `GPA_UPDATE`) and `REGISTRAR_LOG_SEQ` if they do not already exist.
- **Baseline Queries:**
  - Computes active enrollments, total credits, and tuition (`150,000 RWF` per credit) for students `1001` through `1010`.
  - Summarizes grade distributions (`A` through `F` and ungraded counts) for `CS%` courses.
  - Audits existing standalone functions and procedures in `USER_OBJECTS`.

### Phase 1: `reg_constants_pkg` (`02_reg_constants_pkg.sql`)
Centralizes business rules, grading thresholds, GPA settings, tuition rates, status strings, and audit action labels so magic numbers and hardcoded strings are avoided across packages:
- **Grade cutoffs:** `90`, `80`, `70`, `60` | **Pass mark:** `60` | **Score bounds:** `0` to `100`
- **Score rounding step:** `0.5` | **GPA divisor:** `25` | **Max GPA:** `4` | **Min GPA for `CS5xx` courses:** `3.0`
- **Tuition rate:** `150000` RWF per credit | **Active status:** `'Active'` | **Log action constants**

### Phase 2: `reg_util_pkg` (`03_reg_util_pkg.sql`)
Provides reusable formatting, calculation, and lookup functions, including overloaded signatures:
- `letter_grade(p_score IN NUMBER) RETURN VARCHAR2`
- `round_score(p_score IN NUMBER) RETURN NUMBER`
- `student_name(p_student_id IN NUMBER) RETURN VARCHAR2` and `student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2`
- `seats_left(p_course_id IN NUMBER) RETURN NUMBER` and `seats_left(p_course_code IN VARCHAR2) RETURN NUMBER`
- `format_rwf(p_amount IN NUMBER) RETURN VARCHAR2`

### Phase 3: `registrar_pkg` (`04_registrar_pkg.sql`)
Manages enrollment, scoring, GPA recalculation, audit logging, and session counters:
- **Private Helpers:**
  - `can_enroll`: Checks student existence/active status, course existence, duplicate enrollment, seat availability, and `CS5xx` GPA eligibility.
  - `log_action`: Inserts audit records into `REGISTRAR_LOG`.
- **Public Procedures:**
  - `enroll_student` (overloaded by `p_course_id` and `p_course_code`)
  - `record_score` (validates, rounds, assigns letter grade, updates `ENROLLMENTS`, and logs)
  - `recalculate_gpa` (calculates average score, converts to GPA capped at `4.00`, updates `STUDENTS`, and logs changes)
  - `print_session_summary` and `reset_session`
- **Package Initialization Block:** Captures the session start timestamp and detects the current semester from `COURSES`.

### Phase 4: `report_pkg` (`05_report_pkg.sql`)
Provides tuition calculations and formatted console reports:
- `tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER`
- `tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER`
- `student_transcript(p_student_id IN NUMBER)`
- `course_report(p_department IN VARCHAR2 DEFAULT NULL)`

### Phase 5: Integration & Package Management (`06_integration_test.sql` & `07_package_management.sql`)
- **Integration Testing (`06_integration_test.sql`):** Tests valid enrollment, duplicate enrollment, low GPA on `CS5xx`, suspended student, full course, missing course, seat counts, valid/invalid scores, GPA recalculation, tuition calculation, session summary/reset, and transaction `ROLLBACK` verification.
- **Package Management (`07_package_management.sql`):** Inspects `USER_OBJECTS`, `USER_SOURCE`, and `USER_DEPENDENCIES`, tests body recompilation (`ALTER PACKAGE registrar_pkg COMPILE BODY`), and reviews legacy standalone functions/procedures and their dependencies.

## Execution Order

Run the scripts in sequence in an Oracle SQL Developer worksheet or SQL*Plus session with `SET SERVEROUTPUT ON;`:

1. `01_setup_and_baseline.sql` — Create audit objects and run baseline queries.
2. `02_reg_constants_pkg.sql` — Compile `reg_constants_pkg` specification and verify status.
3. `03_reg_util_pkg.sql` — Compile `reg_util_pkg` specification and body, then run verification queries.
4. `04_registrar_pkg.sql` — Compile `registrar_pkg` specification and body, then run unit tests.
5. `05_report_pkg.sql` — Compile `report_pkg` specification and body, then run report/tuition tests.
6. `06_integration_test.sql` — Run end-to-end integration tests (ends with `ROLLBACK` to restore test data).
7. `07_package_management.sql` — Run object, dependency, recompilation, and legacy object checks.

## Notes & Observations

- **Constant Naming Consistency:** In `reg_util_pkg`, `round_score` references `reg_constants_pkg.c_round_step` whereas `reg_constants_pkg` defines `c_score_rounding_step`; similarly, `report_pkg` references `reg_constants_pkg.c_tuition_per_cr` whereas `reg_constants_pkg` defines `c_tuition_per_credit`. Ensure constant names align across specifications and bodies when compiling from scratch on a clean schema.
- **Legacy Standalone Objects:** Phase 5 inspects standalone objects and dependencies to identify legacy routines (such as `PR_ENROLL_STUDENT`, `PR_RECORD_SCORE`, `PR_RECALCULATE_GPA`, `PR_COURSE_REPORT`, and `FN_CAN_ENROLL`) before any cleanup or deprecation.