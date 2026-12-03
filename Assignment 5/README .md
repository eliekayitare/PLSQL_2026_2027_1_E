# Assignment 5 -- AUCA Registrar Module 2.0 (Packages)

**Course:** INSY 8311 -- Database Development with PL/SQL\
**Project:** AUCA Registrar Module 2.0\
**Database:** Oracle\
**Language:** PL/SQL

## 1. Introduction

This assignment extends the AUCA Registrar database by organizing
registrar operations into reusable PL/SQL packages. The work uses the
database structure prepared in the earlier Registrar Module assignment.

The aim is to group shared constants, utility functions, registrar
procedures, and reporting routines into separate packages so they can be
maintained and reused more easily.

## 2. Assignment Phases

  -----------------------------------------------------------------------------
  Phase                   File                          Description
  ----------------------- ----------------------------- -----------------------
  Phase 0                 `01_setup_and_baseline.sql`   Checks the existing
                                                        registrar tables and
                                                        records the starting
                                                        database state.

  Phase 1                 `02_reg_constants_pkg.sql`    Creates
                                                        `REG_CONSTANTS_PKG` for
                                                        shared constants.

  Phase 2                 `03_reg_util_pkg.sql`         Creates `REG_UTIL_PKG`
                                                        with reusable utility
                                                        functions, including
                                                        score rounding,
                                                        letter-grade
                                                        calculation, and seat
                                                        calculations.

  Phase 3                 `04_registrar_pkg.sql`        Creates `REGISTRAR_PKG`
                                                        for enrollment, score
                                                        recording, GPA
                                                        recalculation, and
                                                        related registrar
                                                        operations.

  Phase 4                 `05_report_pkg.sql`           Creates `REPORT_PKG`
                                                        for tuition
                                                        calculations, student
                                                        transcripts, and course
                                                        reports.

  Phase 5                 `06_integration_test.sql`     Runs integration tests
                                                        for the packages and
                                                        registrar operations.

  Phase 5                 `07_package_management.sql`   Checks package status
                                                        and supports package
                                                        management and
                                                        validation.
  -----------------------------------------------------------------------------

## 3. Main Packages

### REG_CONSTANTS_PKG

Stores shared constants so common values are defined in one place and
reused by other packages.

### REG_UTIL_PKG

Provides reusable functions for calculations and common registrar tasks.
It includes score rounding, letter-grade calculation, and overloaded
seat-availability calculations.

### REGISTRAR_PKG

Contains the main registrar operations, including enrollment, score
recording, GPA recalculation, and session-related counters.

### REPORT_PKG

Provides reporting and calculation routines, including tuition
calculations, student transcripts, and course reports.

## 4. Testing

The integration tests cover successful and rejected enrollment attempts,
GPA and course-capacity rules, score rounding and grade assignment, GPA
recalculation, tuition calculations, and package session behaviour.

The recorded integration-test checks included: - A successful enrollment
and rejection of invalid enrollment cases. - Both `seats_left` overloads
returning 14 in the test scenario. - A score of 87.3 being rounded to
87.5 and assigned grade B. - An invalid score of 105 being rejected
without changing the stored value. - A GPA test changing the tested
value from 2.80 to 3.05. - Tuition calculations for students 1001 and
1010. - Session counter and reset tests.

The SQL output produced when running the scripts is the evidence of the
actual results. If a test is rerun after database data has changed, its
output may differ.

## 5. How to Run the Scripts

1.  Open Oracle SQL Developer.
2.  Connect to the Oracle database containing the registrar tables.
3.  Open the SQL files in the order shown in the phase table.
4.  Run each script using **F5 (Run Script)**.
5.  Review Script Output and check for compilation errors or failed
    tests.
6.  Run the integration and package-management scripts after the
    packages have been created.

## 6. Validation

The packages should compile successfully and be valid in the Oracle
schema. The integration tests should show the expected success or
rejection behaviour for each test case. Check the actual SQL Developer
output before submitting.

## 7. Conclusion

This assignment organizes registrar operations into reusable PL/SQL
packages. It brings shared constants, utility functions, registrar
procedures, and reporting routines together in a structured way and
tests how the packages work with the existing registrar database.
