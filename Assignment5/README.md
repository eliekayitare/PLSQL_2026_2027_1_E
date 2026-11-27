# Registrar Module 2.0 – PL/SQL Assignment 5

**Student:** Keza Edwina | **ID:** 28073
**Branch:** `28073_keza_edwina_assignment5`
**Database:** Oracle XE, pluggable database `XEPDB1`, schema `lecturer`

## 1. What this project does

Registrar Module 2.0 replaces the standalone functions and procedures of Assignment 4 with four packages that handle enrollment, scoring, GPA, tuition and reports.

| Package | Role |
|---|---|
| `reg_constants_pkg` | Specification only. Every fixed value (grade limits, score range, GPA divisor, tuition rate, status values, log action names) is defined once. |
| `reg_util_pkg` | Read-only helper functions usable inside SELECT: `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf`. |
| `registrar_pkg` | Enrollment, score recording, GPA recalculation, session summary and reset. Holds private state and the private `can_enroll` and `log_action`. |
| `report_pkg` | `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report`. |

## 2. Files

| File | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | Creates `registrar_log` and its sequence if missing, runs the three baseline queries |
| `02_reg_constants_pkg.sql` | 1 | Constants package |
| `03_reg_util_pkg.sql` | 2 | Utility package with overloading and a proof query |
| `04_registrar_pkg.sql` | 3 | Registrar package |
| `05_report_pkg.sql` | 4 | Report package and demonstrations |
| `06_integration_test.sql` | 5 | Integration test P1 to P15 in one rolled-back transaction |
| `07_package_management.sql` | 5 | Package status, dependencies, recompile, drop of old standalone objects |
| `28073_keza_edwina_assignment5.pdf` | all | Report with code and test evidence |

## 3. How to run

Connect as `lecturer` to `XEPDB1` and run the scripts in order, 01 to 07, with **Run Script (F5)**.

1. Run `01` to `05` once each.
2. Run `06_integration_test.sql` in **one go**, without recompiling any package in between, because the session counters live in package memory.
3. Run `07_package_management.sql` last. Before running it, make sure no standalone object from another assignment needs to be kept (see the commented exclusion line in step 4c).

For test P14, uncomment the `can_enroll` block in `06`, run it once, take the screenshot of the PLS-00302 error, then comment it out again.

## 4. Business rules implemented

| Rule | Where |
|---|---|
| R1 student must be Active | `registrar_pkg.can_enroll` |
| R2 no duplicate enrollment | `registrar_pkg.can_enroll` |
| R3 course must have a free seat | `registrar_pkg.can_enroll` via `reg_util_pkg.seats_left` |
| R4 500-level courses need GPA ≥ 3.0 | `registrar_pkg.can_enroll` |
| R5 score 0 to 100, rounded to the nearest 0.5 | `registrar_pkg.record_score`, `reg_util_pkg.round_score` |
| R6 letter grade A/B/C/D/F | `reg_util_pkg.letter_grade` |
| R7 GPA = average score / 25, 2 decimals, maximum 4 | `registrar_pkg.recalculate_gpa` |
| R8 every action is logged | private `registrar_pkg.log_action` |
| R9 packages never COMMIT | the caller controls the transaction |
| R10 tuition = credits × RWF 150,000 | `report_pkg` |

## 5. Design answers

**Why a package and not standalone objects?** A package groups related code, hides internals behind a specification, lets several subprograms share state, and is loaded into memory once. When a package body changes, the specification stays valid, so callers are not invalidated.

**What is package state and how long does it live?** The variables declared in the body of `registrar_pkg` (`g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates`, `g_session_start`, `g_semester`) belong to one database session. They are created the first time the package is used in that session, they are private to that session, and they disappear when the session ends or when the package is recompiled.

**Does ROLLBACK reset the counters?** No. ROLLBACK undoes database changes only. The counters are PL/SQL memory, so after the rollback the summary still shows the numbers from the test, until `reset_session` is called. This is why `06` prints the summary after the ROLLBACK and before `reset_session`, and then prints it again after the reset (P13).

**What does the initialization section do?** The `BEGIN ... END registrar_pkg;` block at the end of the body runs once per session, on first use. It records the session start time and reads the current semester from `courses`.

**What is overloading and how does Oracle choose a version?** Two subprograms with the same name in one package are allowed if their parameter lists differ in number, order or datatype family. Oracle chooses at compile time from the actual parameters: `student_name(1001)` uses the NUMBER version and `student_name('ana','K')` the two-VARCHAR2 version; `seats_left(103)` uses the NUMBER version and `seats_left('CS202')` the VARCHAR2 version. Parameter names or the RETURN type alone do not make an overload valid.

**Why is `can_enroll` private, and why does P14 fail?** `can_enroll` is declared only in the package body, not in the specification. Code outside the package can see only the specification, so `registrar_pkg.can_enroll(1010, 103)` raises `PLS-00302: component 'CAN_ENROLL' must be declared`. This forces all callers to go through `enroll_student`, so rules and logging cannot be bypassed.

**Why does the code-based `enroll_student` call the ID-based one?** So the enrollment logic exists in exactly one place. The code version only finds `course_id` and delegates. The same applies to `seats_left('CS202')`, which calls `seats_left(course_id)`.

**Why no COMMIT in the packages?** The caller decides when a transaction is final. This is what lets `06_integration_test.sql` run all tests and undo them with one ROLLBACK, leaving the data as before (P15).

**What does `07_package_management.sql` prove?** It lists the status of the four packages, shows through `USER_DEPENDENCIES` which packages depend on `reg_constants_pkg` and `reg_util_pkg`, recompiles the body of `registrar_pkg`, confirms no package uses a standalone function or procedure, and drops the old Assignment 4 standalone objects.

## 6. Git

```bash
git checkout -b 28073_keza_edwina_assignment5
git branch --show-current
git add Assignment5/
git commit -m "Add Assignment 5 files"
git push -u origin 28073_keza_edwina_assignment5
```

Never push to `main` and do not open a pull request.
