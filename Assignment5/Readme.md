# Assignment 5: Registrar Module 2.0 – Packages

**Adventist University of Central Africa (AUCA)**  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Djamaladine Salim  
**Student ID:** 25962  
**Database:** Oracle XEPDB1  

## 1. Introduction

This assignment reorganizes the Registrar Module developed in Assignment 4 into four PL/SQL packages. The packages group shared constants, utility functions, registrar operations, reports, and tuition calculations.

The module applies the business rules from the assignment, including active-student enrollment, duplicate and capacity checks, GPA requirements for 500-level courses, score validation and rounding, grade calculation, GPA updates, logging, and tuition calculation.

## 2. Project files

The `Assignment5` folder contains the following scripts. Run them in numerical order in Oracle SQL Developer with the correct XEPDB1 connection.

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Checks or creates the registrar log objects and runs the SQL baseline queries. |
| `02_reg_constants_pkg.sql` | Creates the constants package specification. |
| `03_reg_util_pkg.sql` | Creates shared functions and overloaded functions. |
| `04_registrar_pkg.sql` | Creates enrollment, score, GPA, logging, and session-management routines. |
| `05_report_pkg.sql` | Creates tuition functions, student transcript, and course report. |
| `06_integration_test.sql` | Runs the integration tests and verifies rollback. |
| `07_package_management.sql` | Checks package status, dependencies, recompiles the registrar package body, and retires old standalone objects. |

Enable **DBMS Output** before running scripts that print messages. Use **F5 (Run Script)** in SQL Developer.

## 3. Package structure and dependencies

### `REG_CONSTANTS_PKG`

This package specification stores the fixed values used by the module, such as grade boundaries, score limits, rounding step, GPA divisor and maximum, minimum GPA for 500-level courses, tuition rate, status values, and log action names.

It is a constants-only package, so it does not require a package body.

### `REG_UTIL_PKG`

This package provides shared, read-only functions:

- `letter_grade`
- `round_score`
- `student_name` (two overloaded versions)
- `seats_left` (two overloaded versions)
- `format_rwf`

The functions are public because other packages and SQL queries need to use them. The course-code version of `seats_left` delegates to the course-ID version so the calculation is not duplicated.

### `REGISTRAR_PKG`

This package handles enrollment, score recording, GPA recalculation, and session summaries.

Its public interface contains the two `enroll_student` overloads, `record_score`, `recalculate_gpa`, `print_session_summary`, and `reset_session`.

The eligibility function `can_enroll`, the logging procedure `log_action`, session counters, session start time, and current-semester variable are private. They are implementation details and should not be called directly by other programs.

### `REPORT_PKG`

This package provides tuition calculations, student transcripts, and course reports.

Its public routines are `tuition_for_student`, `tuition_for_credits`, `student_transcript`, and `course_report`.

### Dependency overview

- `REG_UTIL_PKG` uses constants from `REG_CONSTANTS_PKG`.
- `REGISTRAR_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- `REPORT_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- The packages are organized so shared values and utility calculations are defined once and reused.

## 4. Test results

The following results are based on the SQL Developer output available during preparation of this draft. Replace or update them if the final rerun produces different results.

### Phase 4 – Report package

- `REPORT_PKG` specification compiled as `VALID`.
- `REPORT_PKG` body compiled as `VALID`.
- No compilation errors were reported for `REPORT_PKG`.
- Tuition queries returned results for students 1001 to 1010.
- The transcript and course-report output should be attached in the final report after capturing the SQL Developer screenshots.

### Phase 5 – Integration test

| Test | Expected result | Actual result recorded |
|---|---|---|
| P1 | Enrolled | Enrolled |
| P2 | Rejected: ALREADY ENROLLED | Rejected: already enrolled |
| P3 | Rejected: GPA TOO LOW | Rejected: GPA too low |
| P4 | Rejected: STUDENT NOT ACTIVE | Rejected: student not active |
| P5 | Rejected: COURSE FULL | Rejected: course full |
| P6 | Rejected: COURSE NOT FOUND | Rejected: course not found |
| P7 | Both `seats_left` versions return 14 | Both returned 14 |
| P8 | Score saved: 87.5 (B) | Score saved: 87.5 (B) |
| P9 | Rejected; score unchanged | Rejected; score remained 80 |
| P10 | GPA: 2.80 to 3.05 | GPA: 2.82 to 3.05 |
| P11 | RWF 2,100,000 and RWF 1,500,000 | Both expected tuition amounts returned |
| P12 | Enrolled 1, rejected 5, saved scores 1, rejected scores 1, GPA updates 1 | Counters matched |
| P13 | All counters reset to zero | All counters reset to zero |
| P14 | External call to private `can_enroll` gives PLS-00302 | Separate screenshot/test still required |
| P15 | 75 enrollments and no test log rows | 76 enrollments after rollback; no test log rows |

### Difference from the assignment's expected results

The assignment expects 75 enrollment rows after rollback. The database output available for this draft showed 76 rows. The earlier baseline also showed 76, so rollback restored the database to its starting state. The extra row has not been identified in the available output. It should be investigated rather than deleted just to force the expected count.

The assignment expects the GPA for student 1010 to start at 2.80. The recorded output showed 2.82 before recalculation and 3.05 afterward. The actual starting GPA should be checked against the student's data and the scores used by the calculation.

## 5. Package management

The package status output showed the package specifications as valid and the package bodies that exist as valid. `REG_CONSTANTS_PKG` has no body by design.

The package-management output still showed some old Assignment 4 standalone routines. The cleanup was not fully completed because the script skipped objects with dependencies. The dependency order must be checked and the remaining standalone routines safely dropped before the final submission.

## 6. README questions

### Question 1: Why does `REG_CONSTANTS_PKG` have no body, and what would need recompiling if the tuition rate changed?

The package contains only public constants and does not contain executable procedures or functions. Therefore, the specification is enough and a package body is not needed.

If the tuition constant changes, the constants package specification must be recompiled. Packages that depend on the specification may also need recompilation, depending on Oracle's dependency and invalidation handling.

### Question 2: When does package initialization run?

A package initialization section runs when the package is first referenced in a database session. It initializes the package's session variables and records the session start time. Calling the package again in the same session does not normally rerun initialization. A new database session has its own package state and runs initialization again when the package is first referenced.

### Question 3: Why do session counters not roll back with the database transaction?

Package variables are held in session memory, not stored as transactional table data. A database `ROLLBACK` reverses changes to tables, including enrollment and log rows, but it does not automatically restore PL/SQL package variables. The counters therefore remain at their current values until `reset_session` is called or the session ends.

### Question 4: Why does changing a package body not normally force dependent programs to recompile, while changing its specification can?

The package specification defines the public interface used by other programs. Changing it can affect the declarations that dependent programs compile against, so Oracle may invalidate those dependents. Changing only the body does not normally change the public interface, so dependent programs can continue using the same specification.

## 7. Lessons learned

This assignment helped me understand how packages organize related PL/SQL routines and make a database module easier to maintain. I also learned how to use package specifications to control which routines are public, how to keep helper routines private, how overloading works, and how package variables maintain state during a session.

I also learned that database transactions and package session variables behave differently. A rollback restores table changes, but it does not reset counters stored in package memory.

## 8. Challenges

One challenge was correcting the report package so that both its specification and body compiled successfully. Another was checking the integration-test results against the expected values. The database contained 76 enrollment rows instead of the 75 stated in the assignment, and the GPA before recalculation differed slightly from the expected starting value. The package-management script also identified old standalone routines that still had dependencies and therefore needed safer cleanup.

## 9. Screenshots to add

Add screenshots from SQL Developer in the corresponding places in the PDF report. Each screenshot should show the relevant script execution or query output clearly.

- Phase 0: log objects and baseline query results.
- Phase 1: constants package creation and status.
- Phase 2: utility package compilation and function tests.
- Phase 3: registrar package compilation, enrollment/score/GPA tests, and initialization/session output.
- Phase 4: report package status, tuition query, student transcript, and course report.
- Phase 5: P1–P15 integration-test output, including the private-access test and rollback verification.
- Phase 6: package status, dependencies, recompilation, and final standalone-object list.

## 10. Conclusion

The assignment reorganizes the Registrar Module into four packages for constants, shared utilities, registrar operations, and reporting. The available output confirms that the corrected report package compiled successfully and that the main integration tests produced the expected enrollment, score, tuition, and session-counter results, with the differences recorded above.

Before final submission, the remaining Phase 6 cleanup and the P14 private-access test should be completed, and the Phase 4 report outputs and screenshots should be added. The final PDF should include the exact SQL source code from the submitted scripts and the screenshots of the actual test output.