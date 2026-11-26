# Assignment 5: The AUCA Registrar Module

[View Assignment 5 on GitHub](https://github.com/eliekayitare/PLSQL_2026_2027_1_E/tree/26478_Leon_Christian_Assignment5/26478_Leon_Christian_Assignment5)

| Report detail | Value |
| --- | --- |
| Student Name | Leon Christian |
| Student ID | 26478 |
| Branch | `26478_Leon_Christian_Assignment5` |
| Course | INSY 8311 - Database Development with PL/SQL |

---

## Assignment Overview

Assignment 5 organizes the AUCA registrar module into PL/SQL packages. It
centralizes business constants, groups reusable utility functions, encapsulates
enrollment and score operations, and provides tuition and course-performance
reports.

The implementation demonstrates:

- Shared constants for grading, GPA, tuition, statuses, and audit actions.
- Reusable utility functions, including overloaded student-name and seat-count
functions.
- Encapsulated enrollment, score-recording, GPA-recalculation, logging, and
session-summary operations.
- Tuition calculations, student transcripts, and course-performance reports.
- Integration assertions and package/dependency validation.

## Approach and Testing Process

The work is divided into seven scripts, executed in order:

1. [`01_setup_and_baseline.sql`](./26478_Leon_Christian_Assignment5/01_setup_and_baseline.sql)
   creates the registrar log table and sequence when needed and captures
   baseline enrollment, tuition, grade-distribution, and object information.
2. [`02_reg_constants_pkg.sql`](./26478_Leon_Christian_Assignment5/02_reg_constants_pkg.sql)
   defines and verifies the shared constants package.
3. [`03_reg_util_pkg.sql`](./26478_Leon_Christian_Assignment5/03_reg_util_pkg.sql)
   creates and tests shared functions and overloaded interfaces.
4. [`04_registrar_pkg.sql`](./26478_Leon_Christian_Assignment5/04_registrar_pkg.sql)
   creates and tests enrollment, score, GPA, logging, and session operations.
5. [`05_report_pkg.sql`](./26478_Leon_Christian_Assignment5/05_report_pkg.sql)
   creates and tests tuition functions, student transcripts, and course reports.
6. [`06_integration_test.sql`](./26478_Leon_Christian_Assignment5/06_integration_test.sql)
   runs cross-package assertions and rolls test DML back to a savepoint.
7. [`07_package_management.sql`](./26478_Leon_Christian_Assignment5/07_package_management.sql)
   recompiles packages in dependency order and checks object status, errors,
   dependencies, and legacy routines.

The captured integration run passed **16 assertions** and rolled its test DML
back. The package-management run showed all **seven package objects VALID** and
no compilation errors.

## Challenges Faced

- **Using package constants in SQL:** Package constants are straightforward to
  reference from PL/SQL package code, but the standalone SQL example could not
  reference the tuition constant as a SQL expression. The utility verification
  therefore passes the sample amount directly, while the tuition package uses
  the centralized constant internally.
- **Keeping package internals private:** The student-average calculation is a
  private helper in `REGISTRAR_PKG`; it is called from within that package rather
  than through the public package interface.
- **Preserving existing database objects:** The final management phase
  inventories legacy standalone routines instead of dropping them, avoiding
  unintended disruption to callers outside the assignment scripts.

## Lessons Learned

1. **Package specifications define the public contract:** Callers can access
   only the routines and declarations exposed by a package specification.
2. **Centralized constants improve consistency:** Shared rules and rates are
   easier to maintain when declared once and reused by package bodies.
3. **Overloading supports flexible interfaces:** Related functions and
   procedures can accept different input forms while keeping a cohesive API.
4. **Shared utilities reduce duplicated logic:** Grade conversion, score
   rounding, seat calculations, and formatting can be reused by other packages.
5. **Savepoints make integration tests safer:** Test operations can be verified
   together and rolled back without retaining test changes.
6. **Check dependencies before retiring routines:** Existing standalone
   functions and procedures should not be removed until their external callers
   have been considered.

## Files Submitted

1. [Assignment 5 PDF report](./26478_Leon_Christian_Assignment5.pdf)
2. [Assignment 5 Markdown report](./26478_Leon_Christian_Assignment5.md)
3. [Setup and baseline script](./26478_Leon_Christian_Assignment5/01_setup_and_baseline.sql)
4. [Constants package script](./26478_Leon_Christian_Assignment5/02_reg_constants_pkg.sql)
5. [Utility package script](./26478_Leon_Christian_Assignment5/03_reg_util_pkg.sql)
6. [Registrar package script](./26478_Leon_Christian_Assignment5/04_registrar_pkg.sql)
7. [Reporting package script](./26478_Leon_Christian_Assignment5/05_report_pkg.sql)
8. [Integration test script](./26478_Leon_Christian_Assignment5/06_integration_test.sql)
9. [Package management script](./26478_Leon_Christian_Assignment5/07_package_management.sql)
10. [Assignment 5 screenshots](./image/26478_Leon_Christian_Assignment5/)