# Assignment 5 – Registrar Module 2.0

**Author:** Manzi Kevin  
**Student ID:** 28242  
**Branch:** `28242_manzi_kevin_assignment5`

## 1. Introduction

This assignment focuses on improving the Registrar Module developed in Assignment 4. In the previous assignment, the system used separate PL/SQL functions and procedures. Managing many standalone objects and repeating fixed values made the system more difficult to maintain.

In Assignment 5, related functions, procedures, and constants were organized into four PL/SQL packages. This improves code organization, encourages reuse, and separates public routines from private routines used internally.

The project follows the registrar business rules, including student eligibility, duplicate enrollment prevention, course capacity, score validation, grade calculation, GPA updates, activity logging, and tuition calculation.

The four packages developed are `REG_CONSTANTS_PKG`, `REG_UTIL_PKG`, `REGISTRAR_PKG`, and `REPORT_PKG`.

**Database and software used:** Oracle Database, Oracle SQL Developer, and PL/SQL.

## 2. Project Structure

The project files are organized in the `Assignment5` folder and arranged according to the required execution order.

- `01_setup_and_baseline.sql` – prepares the database and performs baseline checks.
- `02_reg_constants_pkg.sql` – defines shared constants used throughout the module.
- `03_reg_util_pkg.sql` – contains reusable utility functions and overloaded functions.
- `04_registrar_pkg.sql` – manages student enrollment, score recording, GPA recalculation, and session information.
- `05_report_pkg.sql` – provides tuition calculation and reporting functionality.
- `06_integration_test.sql` – tests the packages together using the required integration scenarios.
- `07_package_management.sql` – checks package status, dependencies, recompilation, and old standalone routines.
- `README.md` – documents the project and its implementation.
- `28242_manzi_kevin_assignment5.pdf` – contains the assignment report, code, and testing evidence.

## 3. Package Descriptions

### 3.1 REG_CONSTANTS_PKG

This package stores common constants used throughout the Registrar Module. These include grade boundaries, score limits, GPA rules, tuition fees, student and enrollment statuses, and log action names.

Keeping these values in one package avoids repeating fixed values in different parts of the code and makes future changes easier to manage.

### 3.2 REG_UTIL_PKG

This package provides reusable utility functions. It includes functions for determining letter grades, rounding scores, retrieving student names, checking available course seats, and formatting amounts in Rwandan francs.

It also demonstrates function overloading. Functions such as `student_name` and `seats_left` have different versions that accept different parameter types.

### 3.3 REGISTRAR_PKG

This package manages the main registrar operations. It contains public procedures for enrolling students, recording scores, recalculating GPA, printing session summaries, and resetting session counters.

It also contains private routines that support internal operations, including checking enrollment eligibility and recording actions in the log table.

The package maintains session counters and uses an initialization section to record the session start time and current semester.

### 3.4 REPORT_PKG

This package provides reporting and tuition calculation functionality.

Its functions calculate tuition based on the number of credits and the tuition rate. The `tuition_for_student` function calculates a student's tuition using the credits from their active enrollments and calls `tuition_for_credits` to apply the rate.

## 4. Package Dependencies

The four packages are organized so that shared constants and utility functions can be reused by other packages.

- `REG_CONSTANTS_PKG` provides shared constants used by the other packages.
- `REG_UTIL_PKG` uses constants from `REG_CONSTANTS_PKG`.
- `REGISTRAR_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG` for business rules and reusable operations.
- `REPORT_PKG` uses shared tuition information and utility functionality when calculating and formatting reports.

The package dependencies were inspected using the Oracle `USER_DEPENDENCIES` data dictionary view. This helped verify which packages depend on the shared constants and utility packages.

## 5. Public and Private Package Elements

Public elements are declared in a package specification. They form the interface that other database programs can access.

Private elements are declared only inside a package body. They are used internally and cannot be called directly from outside the package.

In `REGISTRAR_PKG`, the enrollment procedures, score recording procedure, GPA recalculation procedure, session summary procedure, and session reset procedure are public.

The `can_enroll` function and `log_action` procedure are private because they support internal package operations and do not need to be accessed directly by other programs.

The private access test confirmed that `can_enroll` could not be called directly from outside `REGISTRAR_PKG`, as required.

## 6. Testing and Results

The assignment was implemented and tested through the required project phases.

### Phase 0 – Setup and SQL Baseline

The database setup was checked, including the `REGISTRAR_LOG` table and `REGISTRAR_LOG_SEQ` sequence. Baseline queries were executed to inspect tuition, grade distribution, and existing database objects.

### Phase 1 – REG_CONSTANTS_PKG

The constants package was created and checked to confirm that its specification was valid and contained the shared values required by the module.

### Phase 2 – REG_UTIL_PKG

The utility package was tested using queries and function calls. The tests covered letter grades, score rounding, student names, available course seats, invalid inputs, and Rwandan franc formatting. Both overloaded function versions were tested.

### Phase 3 – REGISTRAR_PKG

The registrar package was tested for successful and rejected enrollment requests, score recording, score validation, GPA recalculation, session initialization, session summaries, and resetting counters.

### Phase 4 – REPORT_PKG

The reporting package was tested by calculating student tuition using active enrollment credits and the defined tuition rate. The tuition results were checked against the baseline and integration test requirements.

### Phase 5 – Integration Test and Package Management

The integration tests checked successful enrollment, duplicate enrollment rejection, student eligibility, course capacity, course existence, score validation, GPA recalculation, tuition calculations, and session counters.

The transaction was rolled back, and the database was checked to confirm that the enrollment count returned to 75 and the test records were removed from `REGISTRAR_LOG`.

The package management script checked package status and source information, inspected dependencies, recompiled the `REGISTRAR_PKG` body, and checked the old standalone Assignment 4 routines.

The final object listing showed that all four Assignment 5 packages and their package bodies were `VALID`.

## 7. Lessons Learned

Through this assignment, I learned how to organize PL/SQL functions and procedures into packages and how package specifications and bodies work together.

I also learned how to use constants packages, function overloading, public and private routines, package initialization sections, and session variables.

Another important lesson was understanding package dependencies and how to inspect them using Oracle data dictionary views.

The integration tests also helped me understand transaction management, especially the difference between rolling back database changes and resetting package variables stored in a session.

## 8. Challenges Faced

Some challenges included organizing functions and procedures into the correct packages and understanding how package specifications and package bodies work together.

Testing overloaded functions required checking that Oracle selected the correct version based on the parameter types.

Another challenge was understanding why private routines could not be accessed directly from outside their package.

During integration testing, checking the expected results after rollback and understanding why session counters remained unchanged required careful verification.

Package management also required checking dependencies before attempting to retire old standalone routines.

## 9. Conclusion

Assignment 5 provided practical experience in developing and managing PL/SQL packages. The four packages organized the Registrar Module into separate responsibilities, making the code more reusable and easier to maintain.

The testing process helped verify the package functionality, business rules, dependencies, session behavior, and rollback requirements.

Overall, the assignment improved my understanding of PL/SQL package development, package management, and database transaction handling.

## 10. Answers to the Required README Questions

### Question 1 – Phase 1: REG_CONSTANTS_PKG

**Why does this package have no body, and what would have to be recompiled if the tuition rate changed next year?**

`REG_CONSTANTS_PKG` has no package body because it only contains public constant declarations. It does not need additional procedures or functions to implement.

If the tuition rate changes, the constant in the package specification must be updated and the specification recompiled. Since the specification is the public interface, dependent packages may become invalid and need recompilation. These include packages that reference the changed specification, such as the utility, registrar, and reporting packages where applicable.

### Question 2 – Phase 3: Package Initialization

**When does the initialization section run, and what happens when the package is called again in the same session and then in a new session?**

The initialization section runs automatically the first time a package is referenced in a database session.

It initializes the package variables, records the session start time, reads the current semester, and prints the package loading message.

When the package is called again in the same session, the initialization section does not run again because the package has already been initialized in that session.

When a new database session starts and the package is referenced, the initialization section runs again and creates new session-specific package state.

### Question 3 – Phase 5.1: Session Counters and ROLLBACK

**After the ROLLBACK, why did the counters or not go back to their earlier values?**

The `ROLLBACK` statement reverses database changes made during the transaction, such as enrollment records and log entries.

However, the session counters are package variables stored in memory for the current database session. They are not database table records, so a database rollback does not automatically reset them.

The counters therefore retain their values after rollback until `reset_session` is called or the session ends. The post-rollback summary and reset tests demonstrated this behavior.

### Question 4 – Phase 5.2: Package Body and Specification

**Why does changing a package body not force dependent objects to be recompiled, while changing its specification can?**

The package specification defines the public interface, including the declarations that other database programs use.

The package body contains the implementation of those declarations. When only the body changes and the public interface remains the same, dependent objects can continue using the same declarations.

However, changing the package specification can change the public interface. Dependent objects may then need recompilation because the declarations they rely on may have changed.