# Assignment 5 - Registrar Module Packages

**Student:** Ngarambe Owen Bruno  
**Student ID:** 28038  
**Database:** Oracle XE, XEPDB1, LECTURER account

## Files

   - `01_setup_and_baseline.sql` - Prepares the log objects and runs baseline queries.
    - `02_reg_constants_pkg.sql` - Creates the constants package.
   - `03_reg_util_pkg.sql` - Creates shared utility functions.
  - `04_registrar_pkg.sql` - Creates the enrollment, score and GPA package.
  - `05_report_pkg.sql` - Creates tuition and reporting routines.
- `06_integration_test.sql` - Runs the integration tests and rolls back test changes.
- `07_package_management.sql` - Checks packages and retires the Assignment 4 routines.
- `28038_ngarambe_owen_bruno_assignment5.pdf` - Report with code and screenshots.

## Setup and how to run

1. Connect to the LECTURER account in XEPDB1 using SQL Developer.
2. Run the seven SQL files in number order using F5 and check Script Output.
3. Keep the test in file 06 in the same session so its counters and rollback can be checked.
4. Run file 07 after the tests and rollback. It recompiles a package and drops the named old standalone routines; DDL commits database changes.

## How the packages are organised

- `reg_constants_pkg` holds the fixed values. It has no body because it contains constants only.
- `reg_util_pkg` uses the constants and provides public functions for grades, rounding, names, seats and RWF formatting.
- `registrar_pkg` uses the constants and utility functions. Its public procedures handle enrollment, scores, GPA and session summaries. The eligibility check, logging routine, counters, session start time and semester are private because callers only need the public interface.
- `report_pkg` uses the constants and utility functions for tuition, transcripts and course reports. Its public functions calculate tuition; its public procedures print the reports.

If the tuition rate changes, the constants specification must be updated and recompiled. Packages depending on that specification may become invalid and need recompilation; their status should be checked afterwards. Changing a body alone normally leaves callers valid because its public specification has not changed.

## What I tested

- All four package specifications and the three package bodies were valid. The package error query returned no rows.
- The package tuition matched the SQL baseline for students 1001 to 1010. The Computer Science grade counts matched the baseline too.
- The prescribed integration test returned different results for some cases because the course IDs in my database differ from the examples. In my data, CS202 is 104 and ENG101 is 116.
- A separate check found the IDs by course code, enrolled the student in CS202, saved 87.5 as a B and rejected an enrollment in a full ENG101. The check rolled back its changes.
- After the main test rollback, there were 75 enrollments and no test log rows. The session counters stayed the same until `reset_session` set them to zero, because package variables are session state and are not rolled back with table changes.

## Session initialization

The initialization section runs when the package is first used in a database session. When I called the summary twice in the same session, the loaded message appeared once and both summaries showed the same start time. A new session initializes its own package state; I have not recorded a separate new-session screenshot.

## What I learned

Packages make related routines easier to organise and allow internal helpers to remain private. I also learned that two overloaded routines can be selected by their parameter types, and that session counters do not behave like transactional table data.

## Challenge I faced

The course IDs in the test instructions did not match the IDs in my database. The original P1 was rejected as already enrolled, so the corrected test skips the dependent P8 instead of using an existing enrollment. I kept the original results and added a separate lab-data check using course codes.

