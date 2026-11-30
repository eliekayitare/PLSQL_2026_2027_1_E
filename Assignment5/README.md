# Assignment 5 – Registrar Module 2.0

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Yousif AbuAlgasim  
**Student ID:** 27260  
**University:** Adventist University of Central Africa (AUCA)  
**Branch:** `27260_yousif_abualgasim_assignment5`

> Before submission: the lecturer requires this README to reflect your own work and observations. Review the notes below and rewrite the reflection sections in your own words. In particular, do not claim observations that you did not personally test.

## 1. Project overview

This assignment reorganizes the Registrar Module from standalone functions and procedures into four PL/SQL packages:

- `REG_CONSTANTS_PKG` – centralizes fixed values used by the module.
- `REG_UTIL_PKG` – provides reusable utility functions, including overloaded `student_name` and `seats_left`.
- `REGISTRAR_PKG` – provides enrollment, score recording, GPA recalculation and session-summary operations.
- `REPORT_PKG` – provides tuition calculations, student transcripts and course reports.

The project also includes setup/baseline SQL, an integration test, and a package-management script.

## 2. Package dependencies

The intended dependency flow is:

- `REG_CONSTANTS_PKG` is the central source of fixed values. The other packages use its constants instead of repeating rule values.
- `REG_UTIL_PKG` uses `REG_CONSTANTS_PKG` for grade boundaries and score-rounding rules.
- `REGISTRAR_PKG` uses `REG_CONSTANTS_PKG` for business-rule values and logging action names, and uses `REG_UTIL_PKG` for shared functions such as names, grades and available seats.
- `REPORT_PKG` uses `REG_CONSTANTS_PKG` for the tuition rate and `REG_UTIL_PKG` for formatting, grades and seat calculations.

## 3. Public and private elements

### `REG_CONSTANTS_PKG`

All declared constants are public because the other packages need to read them. The package contains only a specification because it declares constant values and does not need a package body to implement routines.

### `REG_UTIL_PKG`

The public functions are:

- `letter_grade`
- `round_score`
- `student_name` (two overloaded versions)
- `seats_left` (two overloaded versions)
- `format_rwf`

These functions are public because other packages and SQL statements use them. Their implementation is in the package body.

### `REGISTRAR_PKG`

The public procedures are:

- `enroll_student` (overloaded by course ID or course code)
- `record_score`
- `recalculate_gpa`
- `print_session_summary`
- `reset_session`

The validation routine `can_enroll`, logging routine `log_action`, session counters, session start time and semester value are private implementation details. They are kept in the body because callers should use the public operations rather than directly invoking internal validation or logging logic.

### `REPORT_PKG`

The public report operations are:

- `tuition_for_student`
- `tuition_for_credits`
- `student_transcript`
- `course_report`

Their implementation details and cursor logic are kept in the package body.

## 4. README questions

### Question 1 – Why does `REG_CONSTANTS_PKG` have no body, and what must be recompiled if the tuition rate changes?

`REG_CONSTANTS_PKG` has no body because it only declares constants in its specification; it does not implement procedures or functions. If the tuition constant is changed in the package specification, dependent program units may become invalid and must be recompiled so they use the updated specification/value. The dependent packages in this project should therefore be checked and recompiled as needed.

### Question 2 – When does the package initialization section run?

Oracle runs a package's initialization section the first time that package is referenced in a database session. It does not run again for every procedure call in the same session. A new database session gets its own package state, so the initialization section runs again when the package is first referenced in that new session.

**Add your own observed result:** Record whether you saw the `registrar_pkg loaded for ...` message only on the first reference in the same session, and whether it appeared again after opening a new database session. Only include this observation if you actually checked it.

### Question 3 – Why does `ROLLBACK` not restore package counters?

Database changes made in the transaction can be undone by `ROLLBACK`, but package variables are session state held in memory and are not transactional database rows. Therefore, `ROLLBACK` does not automatically restore package counters to their earlier values. `reset_session` is the operation that explicitly sets the counters to zero.

**Important for this test run:** The supplied integration-test output shows that P13 called `reset_session` before the rollback, and the counters were zero at that point. The screenshots therefore confirm that P13 reset the counters, but they do not independently demonstrate non-zero counters persisting after rollback. Do not describe that additional observation as tested unless you run the separate check requested by the lecturer.

### Question 4 – Why does changing a package body not force callers to recompile, while changing its specification can?

The package specification defines the public interface that calling program units depend on. If only the body changes and the specification remains the same, the public interface has not changed, so dependent callers generally do not need recompilation. If the specification changes, the declarations visible to callers may have changed, so dependent program units can become invalid and need recompilation.

## 5. Integration test – actual results

The observed results from `06_integration_test.sql` were:

| Test | Actual result observed |
|---|---|
| P1 | Enrolled Jack Anderson in CS202 (Fall 2024); enrollment ID 121. |
| P2 | Rejected: `ALREADY ENROLLED`. |
| P3 | Rejected: `GPA TOO LOW`. |
| P4 | Rejected: `STUDENT NOT ACTIVE`. |
| P5 | Rejected: `COURSE FULL`. |
| P6 | Rejected: `COURSE NOT FOUND`. |
| P7 | Both `seats_left(103)` and `seats_left('CS202')` returned 14. |
| P8 | Score saved: 87.5 (B). |
| P9 | Score 105 was rejected; the stored score remained 80. |
| P10 | GPA changed from 2.8 to 3.05. |
| P11 | Student 1001 tuition: RWF 2,100,000; student 1010 tuition: RWF 1,500,000. |
| P12 | Enrolled 1; enrollments rejected 5; scores saved 1; scores rejected 1; GPAs updated 1. |
| P13 | All five session counters were reset to 0. |
| P14 | Calling `registrar_pkg.can_enroll` from outside the package produced `PLS-00302`, showing that the routine is not publicly declared. |
| P15 | After rollback: 75 enrollments; 0 test log rows; student 1049 was `Active`; course 115 `MAX_STUDENTS` was 35. |

## 6. Compilation and package management

The final `USER_OBJECTS` check showed the four packages as `VALID`:

- `REG_CONSTANTS_PKG` – `PACKAGE`, `VALID`
- `REG_UTIL_PKG` – `PACKAGE` and `PACKAGE BODY`, both `VALID`
- `REGISTRAR_PKG` – `PACKAGE` and `PACKAGE BODY`, both `VALID`
- `REPORT_PKG` – `PACKAGE` and `PACKAGE BODY`, both `VALID`

The package-management work recompiled the `REGISTRAR_PKG` body and retired the twelve old standalone Assignment 4 functions and procedures after checking dependencies. The cleanup output showed the old objects being dropped.

## 7. Challenges faced

During implementation and compilation, the following issues were encountered and corrected:

- A declaration syntax issue in `REG_CONSTANTS_PKG` involving the order of `CONSTANT` and the datatype.
- A `PLS-221` error when a package constant was referenced directly in a SQL query.
- A sequence-name mismatch in `REGISTRAR_PKG`: `ENROLLMENTS_SEQ` was corrected to `ENROLLMENT_SEQ`.
- Reviewing dependencies and safely removing the twelve old standalone Assignment 4 objects.

Rewrite this section in your own words and add any other difficulty you personally remember.

## 8. Lessons learned – complete in your own words

Write 2–4 sentences about what you personally learned while building and testing the packages. You may consider package specifications and bodies, overloading, public/private elements, package initialization, session state, dependencies, cursors, or rollback behaviour. Use only points you can explain yourself.

## 9. Files and execution order

Run the SQL scripts in numerical order:

1. `01_setup_and_baseline.sql`
2. `02_reg_constants_pkg.sql`
3. `03_reg_util_pkg.sql`
4. `04_registrar_pkg.sql`
5. `05_report_pkg.sql`
6. `06_integration_test.sql`
7. `07_package_management.sql`

The submission folder is `Assignment5/` and contains the seven SQL scripts, this `README.md`, and the PDF report named after the assignment branch.
