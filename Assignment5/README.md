# AUCA Registrar Module 2.0 — Assignment 5

**Course:** INSY 8311 — Database Development with PL/SQL  
**Student:** Mugabe Alexis  
**Student ID:** 20251SEN154  
**Database:** Oracle XEPDB1  
**Branch:** `20251SEN154_mugabe_alexis_assignment5`

## Project files and execution order

1. `01_setup_and_baseline.sql` — idempotently creates the audit table/sequence when absent and captures the required SQL baselines.
2. `02_reg_constants_pkg.sql` — specification-only package centralising module constants.
3. `03_reg_util_pkg.sql` — read-only SQL-callable helpers and overloads.
4. `04_registrar_pkg.sql` — enrollment, scoring, GPA, private validation/logging and session state.
5. `05_report_pkg.sql` — tuition functions, transcript and course report.
6. `06_integration_test.sql` — P1–P15 transactional integration test and rollback verification.
7. `07_package_management.sql` — package status/dependency checks, body recompilation and guarded legacy-object retirement.

Run each script in order as the lecturer/schema owner connected to `XEPDB1`. Use SQL Developer with DBMS Output enabled or SQL*Plus. Do not run Phase 5 management until all package objects compile and the dependency query has been reviewed.

## Existing Assignment 4 schema used

The uploaded Assignment 4 project documents these columns:

- `STUDENTS`: `STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `STATUS`, `GPA`
- `COURSES`: `COURSE_ID`, `COURSE_CODE`, `COURSE_NAME`, `MAX_STUDENTS`, `INSTRUCTOR`, `DEPARTMENT`
- `ENROLLMENTS`: `ENROLLMENT_ID`, `STUDENT_ID`, `COURSE_ID`, `ENROLLMENT_DATE`, `STATUS`, `SCORE`, `GRADE`
- Sequences: `ENROLLMENT_SEQ`; Assignment 4 also created `REGISTRAR_LOG_SEQ`.

**Schema checks required before execution:** Assignment 5 adds a dependency on `COURSES.CREDITS` for tuition and `COURSES.SEMESTER` for the package initialization message. These two columns are not listed in the Assignment 4 README, so confirm them with `DESC COURSES`. If either is named differently or absent, ask the lecturer/inspect the official schema and adjust consistently before running. Do not silently assume a substitute column. Also verify the `REGISTRAR_LOG` table's existing definition if it already exists.

## Package dependency design

- `REG_CONSTANTS_PKG` is the root constants package. It has a specification and no body because it contains only public constants and no executable implementation.
- `REG_UTIL_PKG` depends on `REG_CONSTANTS_PKG`. Its public functions are read-only and suitable for SQL; the course-code `seats_left` overload delegates to the course-ID overload.
- `REGISTRAR_PKG` depends on both constants and utility packages. Its public specification exposes only the required registrar operations. `can_enroll`, `log_action`, counters, start timestamp and semester are private implementation details.
- `REPORT_PKG` depends on constants and utilities. It exposes tuition functions and report procedures; cursor variables and report processing remain private in the body.

Overloaded routines are resolved by argument count and datatype. `student_name(NUMBER)` differs from `student_name(VARCHAR2, VARCHAR2)`; `seats_left(NUMBER)` differs from `seats_left(VARCHAR2)`. Two one-argument overloads both accepting NUMBER would be ambiguous and are not a valid overload distinction.

## Private elements and rationale

- `can_enroll`: internal ordered business-rule validation; callers should use `enroll_student` rather than bypassing the operation.
- `log_action`: centralises audit inserts and prevents callers from creating arbitrary audit events through the package interface.
- Session counters and timestamp: maintain per-session operational statistics without adding database rows.
- Current semester variable: loaded once during package initialization and reused in enrollment messages.
- Cursor declarations and local working variables in `REPORT_PKG`: implementation-only report mechanics.

## README questions — concepts to personalise after testing

### Q1. Why does `reg_constants_pkg` have no body, and what recompiles if tuition changes?

It contains only specification-level constants and no executable subprogram implementation, so a package body is unnecessary. Changing the tuition constant changes the package specification; dependent PL/SQL units may become invalid and need recompilation because their compiled references depend on the specification.

### Q2. When does package initialization run?

A package initialization section runs the first time that package is referenced in a database session. Package state then remains in that session. A second call in the same session does not rerun initialization; a new database session gets fresh package state and runs initialization again. **Add your own observed SQL Developer/SQL*Plus output here**, including the exact message and whether the timestamp/counters reset.

### Q3. Why do counters not roll back?

The counters are package variables held in session memory, not transactional table rows. SQL `ROLLBACK` reverses transactional database changes such as enrollment and audit inserts, but it does not restore ordinary PL/SQL package-variable values. Record your own before/after counter output here.

### Q4. Why does changing a body differ from changing a specification?

Callers compile against the package specification (the public contract). A body-only change that preserves the specification does not change that contract, so callers generally do not need recompilation. A specification change can alter public declarations and invalidate dependent units.

## Integration-test evidence — MUST BE COMPLETED BY STUDENT

The expected outcomes are specified in the assignment. Do not fill the Actual result column until the script has been run against your own XEPDB1 database. Paste the exact DBMS Output and SQL verification results, and insert screenshots for every test in the PDF report.

| Test | Expected result | Actual result (fill from your run) |
|---|---|---|
| P1 | Enrolled | PENDING — run test |
| P2 | Rejected: ALREADY ENROLLED | PENDING — run test |
| P3 | Rejected: GPA TOO LOW | PENDING — run test |
| P4 | Rejected: STUDENT NOT ACTIVE | PENDING — run test |
| P5 | Rejected: COURSE FULL | PENDING — run test |
| P6 | Rejected: COURSE NOT FOUND | PENDING — run test |
| P7 | Both seats_left calls return 14 | PENDING — run test |
| P8 | Score saved: 87.5 (B) | PENDING — run test |
| P9 | Rejected; score unchanged | PENDING — run test |
| P10 | GPA 2.80 → 3.05 | PENDING — run test |
| P11 | Tuition values match assignment baseline | PENDING — run test |
| P12 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | PENDING — run test |
| P13 | All counters 0 after reset | PENDING — run test |
| P14 | Private `can_enroll` call fails with PLS-00302 | PENDING — capture compiler proof |
| P15 | 75 enrollments and no test log rows after rollback | PENDING — run test |

**Important test-data caveat:** P1–P15 assume the lecturer's baseline dataset and the exact IDs/codes supplied in the assignment. If your current data differs, stop and restore/confirm the official baseline rather than changing expected results.

## Lessons and challenges — write from your own experience

After testing, add specific examples of what you learned about `IN`, `OUT`, and `IN OUT`; cursor processing; `SQL%ROWCOUNT`; exception handling; SQL-callable functions; caller-controlled transactions; and audit logging. List actual compile/runtime errors, their causes, and the fixes you made. Do not claim a challenge or successful test that you did not personally encounter/verify.

## Git submission workflow

The lecturer requires work on the class repository only, in a dedicated branch (not `main`), with incremental commits and a push. Do not create a separate repository, push to `main`, or open a PR into `main`.

```bash
git clone <official-class-repository-url>
cd <class-repository-folder>
git switch -c 20251SEN154_mugabe_alexis_assignment5
# Copy this Assignment5 folder into the class repository root.
git add Assignment5
git commit -m "Assignment 5 phase 0: setup and SQL baseline"
git commit -am "Assignment 5: implement constants and utility packages"
git add Assignment5
git commit -m "Assignment 5: implement registrar and reporting packages"
git add Assignment5
git commit -m "Assignment 5: add integration tests and package management"
git push -u origin 20251SEN154_mugabe_alexis_assignment5
```

Replace the placeholder repository URL with the lecturer-provided class repository URL. Review `git status` and `git branch --show-current` before pushing.
