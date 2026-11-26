
# PL/SQL Assignment 5

## Registrar Module 2.0 — Package-Based Design

| | |
|---|---|
| **Student** | Leon Christian |
| **Student ID** | 26478 |
| **Course** | PL/SQL |
| **Assignment** | Assignment 5 |
| **Project** | Registrar Module 2.0 |

---

## Abstract

This assignment organizes the registrar application into PL/SQL packages. The work establishes a baseline, centralizes business constants, groups shared utility functions, encapsulates enrollment and score operations, and adds tuition and performance reporting. Integration tests exercise the packages together, followed by a package-status and dependency review.

The implementation is divided into Phases 0–6. The screenshots in this report document the script output for every phase. The Phase 5 integration run reports **16 passing assertions**, and the final package review reports **seven valid package objects and no compilation errors**.

## Contents

1. [Introduction and scope](#introduction-and-scope)
2. [Phase 0 — Setup and SQL baseline](#phase-0--setup-and-sql-baseline)
3. [Phase 1 — Constants package](#phase-1--constants-package)
4. [Phase 2 — Shared utility package](#phase-2--shared-utility-package)
5. [Phase 3 — Registrar package](#phase-3--registrar-package)
6. [Phase 4 — Reporting package](#phase-4--reporting-package)
7. [Phase 5 — Integration testing](#phase-5--integration-testing)
8. [Phase 6 — Package management](#phase-6--package-management)
9. [Implementation notes and lessons](#implementation-notes-and-lessons)
10. [Conclusion](#conclusion)
11. [Execution guide](#execution-guide)

## Introduction and scope

The assignment develops the registrar module using packages to provide shared constants, reusable functions, transaction-related procedures, and reporting. The implementation separates public package interfaces from their bodies, uses private routines where appropriate, and verifies behavior through SQL output and PL/SQL assertions.

The work is organized in the following scripts:

| Phase | Script | Main purpose |
|---|---|---|
| 0 | `01_setup_and_baseline.sql` | Prepare logging objects and capture baseline values |
| 1 | `02_reg_constants_pkg.sql` | Define shared business constants |
| 2 | `03_reg_util_pkg.sql` | Implement reusable utility functions and overloads |
| 3 | `04_registrar_pkg.sql` | Manage enrollment, scores, GPA, logging, and session state |
| 4 | `05_report_pkg.sql` | Calculate tuition and produce student/course reports |
| 5 | `06_integration_test.sql` | Verify interactions across packages |
| 6 | `07_package_management.sql` | Recompile and inspect packages and dependencies |

The package implementation applies the assignment's registrar rules for student eligibility, duplicate enrollment, seat capacity, 500-level course GPA requirements, score validation and grading, GPA calculation, action logging, and tuition.

## Phase 0 — Setup and SQL baseline

**Script:** `01_setup_and_baseline.sql`

### Work completed

- Created `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ` only when they were absent, allowing the setup to run against a fresh or previously prepared database.
- Queried tuition and active-enrollment totals for students 1001–1010.
- Captured a Computer Science grade-distribution baseline, including ungraded enrollments.
- Listed existing standalone functions and procedures for comparison with the package-based implementation.

### Observed result

The setup confirmed that the log table and sequence were present. In the baseline output, student 1001 had 14 active credits and tuition of **2,100,000 RWF**; student 1010 had no active enrollments and a tuition total of **0 RWF**. The grade-distribution query also included an ungraded count.

### Evidence

![Phase 0 setup and tuition/grade baseline output](image/26478_Leon_Christian_Assignment5/P0%20-%201.png)

![Phase 0 standalone routine inventory](image/26478_Leon_Christian_Assignment5/P0%20-%202%20.png)

## Phase 1 — Constants package

**Script:** `02_reg_constants_pkg.sql`

### Work completed

Created `REG_CONSTANTS_PKG` to hold shared values used throughout the registrar module, including:

- Grade boundaries and score limits.
- The pass mark and score-rounding increment.
- GPA divisor and maximum GPA.
- The minimum GPA for 500-level courses.
- Tuition per credit.
- Enrollment statuses and registrar log action names.

Because this package contains only constant declarations, it consists of a package specification and does not require a package body. A PL/SQL verification block prints representative constants.

### Observed result

The package compiled, and the verification output displayed the configured grade threshold, GPA divisor, tuition rate, active status, and enrollment action.

### Evidence

![Phase 1 constants package compilation and verification](image/26478_Leon_Christian_Assignment5/P1.png)

## Phase 2 — Shared utility package

**Script:** `03_reg_util_pkg.sql`

### Work completed

Created `REG_UTIL_PKG` with reusable functions for:

- Converting a score to a letter grade.
- Rounding scores to the nearest 0.5.
- Returning a student's name by ID or by first and last name.
- Calculating seats remaining by course ID or course code.
- Formatting amounts as RWF currency.

The overloaded functions provide alternate input forms while reusing the package's common logic. These utility functions do not perform DML.

### Observed result

The package specification and body compiled. The verification queries displayed letter grades, resolved both student-name and seat-count overloads, and formatted a 14-credit tuition example as **RWF 2,100,000.00**.

### Evidence

![Phase 2 utility package output and function checks](image/26478_Leon_Christian_Assignment5/P2.png)

## Phase 3 — Registrar package

**Script:** `04_registrar_pkg.sql`

### Work completed

Created `REGISTRAR_PKG` to encapsulate registrar operations. Its public interface includes enrollment by course ID or course code, score recording, GPA recalculation, and session-summary/reset procedures. The package body contains private routines for enrollment eligibility, action logging, and student-average calculation, as well as session counters and a package initialization section.

The package applies validation before making changes and records registrar actions in the log table. The verification block exercises the public operations and rolls back its test DML.

### Observed result

The package and body compiled successfully. The verification output shows an enrollment for Jack Anderson, a duplicate-enrollment rejection, a score saved as **87.5 (B)**, and a GPA recalculation from **2.8 to 3.5**. The session summary displayed operation counters, and the reset call returned them to zero.

### Evidence

![Phase 3 registrar package compilation and behavior checks](image/26478_Leon_Christian_Assignment5/P3.png)

## Phase 4 — Reporting package

**Script:** `05_report_pkg.sql`

### Work completed

Created `REPORT_PKG` with:

- Tuition calculations for a credit total and for a student's active enrollments.
- A student transcript showing course details, scores, grades, GPA, credits, and tuition.
- A course performance report with instructor, seat availability, graded count, average score, performance label, and grade distribution.

The reporting routines reuse the constants and utility packages instead of duplicating tuition, seat-count, or grade logic.

### Observed result

The package and body compiled. The test output showed student 1001's tuition as **RWF 2,100,000.00**, student 1010's tuition as **RWF 0.00**, a transcript for Alice Johnson, and Computer Science course-performance information.

### Evidence

![Phase 4 tuition, transcript, and course report output](image/26478_Leon_Christian_Assignment5/P4.png)

## Phase 5 — Integration testing

**Script:** `06_integration_test.sql`

### Work completed

Added integration assertions covering:

- Grade conversion, score rounding, name formatting, function overloads, and RWF formatting.
- Rejection of an enrollment for a missing student.
- Enrollment by course ID and rejection of a duplicate enrollment by course code.
- Valid score recording, score rounding and grade storage, and rejection of an out-of-range score without overwriting the valid result.
- GPA recalculation and tuition calculations.
- Transcript and course-report calls.
- Logging of enrollment and score actions.

The test block uses a savepoint and rolls back test DML after successful execution. It also rolls back to the savepoint and raises an error if an assertion fails.

### Observed result

The captured integration run reports **16 passing assertions**. The output includes a transcript and course report, confirms that enrollment and score actions were logged, and ends with **“Test DML rolled back.”**

### Evidence

![Phase 5 integration assertions and report output](image/26478_Leon_Christian_Assignment5/P5.png)

![Phase 5 continued output showing final assertions and rollback](image/26478_Leon_Christian_Assignment5/P5%20-%20CONTINOUS.png)

## Phase 6 — Package management

**Script:** `07_package_management.sql`

### Work completed

The package-management script:

1. Recompiles package specifications and bodies in dependency order.
2. Queries package object statuses.
3. Checks `USER_ERRORS` for compilation issues.
4. Inspects package dependencies.
5. Lists the legacy standalone routines that correspond to the package-based functionality.

The legacy routines are inventoried rather than dropped. This avoids removing objects that may still have callers outside this assignment's scripts.

### Observed result

The final status query returned **seven valid package objects**: the constants package specification and the specifications and bodies for the three other packages. The compilation-error query returned no rows. The dependency query displayed package relationships, and the legacy-routine inventory returned 11 existing standalone functions/procedures.

### Evidence

![Phase 6 package status, compilation errors, and dependencies](image/26478_Leon_Christian_Assignment5/P6.png)

![Phase 6 continued legacy standalone routine inventory](image/26478_Leon_Christian_Assignment5/P6%20-%20CONTINOUS.png)

## Implementation notes and lessons

- **Centralized rules:** Keeping thresholds, statuses, and rates in `REG_CONSTANTS_PKG` makes business values easier to maintain consistently.
- **Encapsulation:** Public interfaces expose intended operations while helper routines and session counters remain private to package bodies.
- **Overloading:** Related operations can accept alternative inputs while callers use a single package interface.
- **Reuse:** `REGISTRAR_PKG` and `REPORT_PKG` use shared utility functions instead of maintaining separate copies of the same calculations.
- **Verification:** Baseline queries, package-level checks, integration assertions, and data-dictionary queries provide evidence at different stages.
- **Safe test data handling:** The Phase 3 and Phase 5 test blocks roll back their test changes. The integration test additionally uses a savepoint so failures do not leave its test DML behind.
- **Careful retirement:** The final phase checks legacy standalone routines but leaves them in place until their external dependencies are known.

## Conclusion

The registrar functionality is organized into a constants package, a shared utility package, a registrar operations package, and a reporting package. The captured verification evidence shows successful package compilation, expected behavior across the principal workflows, 16 passing integration assertions, and a final package review with seven valid package objects and no compilation errors.

## Execution guide

Run the scripts in numerical order using an Oracle SQL client with script output enabled:

1. `01_setup_and_baseline.sql`
2. `02_reg_constants_pkg.sql`
3. `03_reg_util_pkg.sql`
4. `04_registrar_pkg.sql`
5. `05_report_pkg.sql`
6. `06_integration_test.sql`
7. `07_package_management.sql`

The SQL scripts are in the [`26478_Leon_Christian_Assignment5`](26478_Leon_Christian_Assignment5/) folder. The screenshots embedded in this report are in [`image/26478_Leon_Christian_Assignment5`](image/26478_Leon_Christian_Assignment5/).
