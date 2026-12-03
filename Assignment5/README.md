# AUCA Registrar Module — Assignment 5

**Name:** Mazimpaka Ikirezi Ora Lesly  
**Student ID:** 27802  
**Course:** Database Development with PL/SQL

## 1. Introduction

This assignment focused on developing the AUCA Registrar Module using Oracle PL/SQL packages. The main purpose was to organize database operations into packages, reuse common functions, manage student enrollment, calculate tuition, generate reports, and test how the packages work together.

## 2. Project Structure

The assignment contains the following SQL files:

```text
Assignment5/
│
├── 01_setup_and_baseline.sql
├── 02_reg_constants_pkg.sql
├── 03_reg_util_pkg.sql
├── 04_registrar_pkg.sql
├── 05_report_pkg.sql
├── 06_integration_test.sql
├── 07_package_management.sql
├── README.md
└── 27802_Mazimpaka_Ikirezi_Ora_Lesly_Assignment5_Report.pdf
```

## 3. Description of the Phases

### Phase 0: Setup and Baseline

The database was checked before creating the packages. The queries displayed student tuition information, Computer Science grade distribution, and existing standalone procedures and functions.

### Phase 1: Constants Package

The `REG_CONSTANTS_PKG` package stores shared values such as grade boundaries, score limits, tuition rates, student statuses, and log action names. This helps avoid repeating the same values in different parts of the project.

### Phase 2: Utility Package

The `REG_UTIL_PKG` package contains reusable functions for:
- Calculating letter grades.
- Rounding scores.
- Retrieving student names.
- Checking available course seats.
- Formatting amounts in RWF.

Some functions use overloaded parameters to accept different types of input.

### Phase 3: Registrar Package

The `REGISTRAR_PKG` package handles the main registrar operations, including student enrollment, score recording, and GPA recalculation.

It also contains private routines, session counters, logging, and package initialization.

### Phase 4: Report Package

The `REPORT_PKG` package generates student transcripts, course reports, and tuition calculations. It uses the constants and utility packages to perform its operations.

### Phase 5: Integration Testing

The integration test script was used to test how the packages work together.

The tests covered:
- Successful student enrollment.
- Rejected enrollment requests.
- Duplicate enrollment and inactive student checks.
- Course capacity and GPA validation.
- Score recording and validation.
- GPA recalculation.
- Tuition calculations.
- Session counters.
- Private routine access.
- Transaction rollback.

### Phase 5.2: Package Management

The package management script was used to:
- Check package compilation status.
- Display package source line counts.
- View package dependencies.
- Recompile the `REGISTRAR_PKG` body.
- Remove old standalone procedures and functions.
- Verify the final package status.

## 4. Important Design Decisions

I used a separate package for constants so that shared values could be maintained in one place.

The utility package contains reusable functions, which reduces repeated code.

The registrar package keeps the main business operations together. Private routines are used for internal operations that should not be called directly from outside the package.

The report package separates reporting operations from enrollment and score management.

## 5. Testing and Results

The packages were compiled and tested using Oracle SQL Developer.

The integration tests demonstrated successful operations and confirmed that invalid operations were rejected using the expected validation rules.

The private routine test confirmed that the private `CAN_ENROLL` routine could not be accessed directly outside `REGISTRAR_PKG`.

The rollback test confirmed that temporary test changes were rolled back and the original database values were restored.

The final package management checks confirmed that all seven package objects were valid and that the old standalone procedures and functions had been removed.

## 6. Challenges and Lessons Learned

During this assignment, I learned how to organize PL/SQL code into packages and how to use package specifications and package bodies.

I also learned how function overloading works, how private procedures and functions are protected inside packages, and how package variables can maintain session information.

Testing the packages together helped me understand exception handling, validation, transaction rollback, and package dependencies.

## 7. Conclusion

This assignment helped me gain practical experience in developing and managing PL/SQL packages. I learned how shared constants, utility functions, registrar operations, and reporting procedures can work together in one database system.

The integration tests and package management checks helped verify that the different parts of the AUCA Registrar Module were working as expected.
