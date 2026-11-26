# PL/SQL Assignment 5
## Registrar Module

**Student:** Manzi Kevin  
**Student ID:** 28242  
**Branch:** `28242_manzi_kevin_assignment5`

---

## Phase 0: Setup and SQL Baseline

### Purpose
Prepare the database environment and establish the initial database baseline before implementing the Registrar Module.

### Implementation
- Checked the existing database tables and their structures.
- Created the `REGISTRAR_LOG` table if it did not already exist.
- Created the `REGISTRAR_LOG_SEQ` sequence if it did not already exist.
- Verified the table constraints and column default values.
- Checked the existing database objects and their validity.
- Executed baseline queries involving students, enrollments, courses, and grade distributions.

### Verification
The setup script executed successfully.

The database checks confirmed the existence of the required logging table and sequence. The table's constraints and default values were also inspected.

---

## Phase 1: reg_constants_pkg (10 points)

### Purpose
Create a package specification named `reg_constants_pkg` to store fixed values used throughout the Registrar Module.

### Implementation
Created the package specification containing the following groups of constants:

1. **Grade boundaries**
   - Grade A: 90
   - Grade B: 80
   - Grade C: 70
   - Grade D: 60
   - Pass mark: 60

2. **Score rules**
   - Minimum score: 0
   - Maximum score: 100
   - Rounding step: 0.5

3. **GPA rules**
   - GPA divisor: 25
   - Maximum GPA: 4
   - Minimum GPA for 500-level courses: 3.0

4. **Tuition**
   - Tuition per credit: 150,000

5. **Status values**
   - Student status: `Active`
   - Enrollment status: `Active`

6. **Log action names**
   - `ENROLL`
   - `ENROLL_REJECTED`
   - `SCORE`
   - `SCORE_REJECTED`
   - `GPA_UPDATE`

### Testing and Verification
- Executed the package creation script in Oracle SQL Developer.
- Confirmed that the package specification compiled successfully.
- No package body was created.

### README Question 1: Why does this package have no body?

The package has no body because it contains only public constant declarations. It does not contain functions, procedures, or other executable implementations that require a package body.

### What would happen if the tuition rate changed next year?

If the tuition rate changes, the value of `c_tuition_rate` must be updated in the package specification and the package must be recompiled.

This allows the Registrar Module to use the updated tuition rate without manually changing the value in every program that references it.


## Phase 2: reg_util_pkg (Shared Functions and Overloading)

### Purpose

Create a package named `reg_util_pkg` containing reusable functions for grade conversion, score rounding, student names, available seats, and tuition formatting.

### Implementation

Created the package specification and package body containing seven functions:

1. `letter_grade` – Converts numerical scores into letter grades.
2. `round_score` – Rounds scores to the nearest 0.5.
3. `student_name` – Retrieves a student's full name using their student ID.
4. `student_name` – Builds a full name using first and last names.
5. `seats_left` – Calculates available seats using course ID.
6. `seats_left` – Calculates available seats using course code.
7. `format_rwf` – Formats amounts in Rwandan Francs (RWF).

### Testing and Verification

- Tested all seven functions in Oracle SQL Developer.
- Verified letter grade conversion, including NULL, high and low scores.
- Tested score rounding using different decimal values.
- Verified both overloaded `student_name` functions.
- Verified both overloaded `seats_left` functions.
- Tested invalid course IDs and course codes.
- Tested RWF amount formatting.
- Confirmed that the package specification and package body compiled successfully with VALID status.

### Overloading Explanation

Oracle identifies the correct overloaded function using the number, order, and datatypes of the arguments passed during a function call.

For example, `student_name` accepts either one NUMBER parameter or two VARCHAR2 parameters. Similarly, `seats_left` accepts either a NUMBER course ID or a VARCHAR2 course code.

Two functions with identical parameter counts and datatypes cannot be overloaded because Oracle would not be able to distinguish between them.

## Submission and Version Control

The work is organized into separate SQL files according to the assignment phases.

Each completed phase is committed and pushed to the GitHub repository using the designated assignment branch.

---

### README Question 2: Package Initialization

The initialization section of `registrar_pkg` runs automatically when the package is first referenced in a database session.

When I called the package a second time in the same session, the initialization section did not run again. The session start time remained unchanged, and all session counters remained at zero.

When I opened a new database session and called the package again, a new session start time was recorded, and all counters started at zero again.


## Conclusion: 
 Package initialization runs once per database session. The package maintains its session variables throughout that session, and a new session creates a fresh package state.

## Phase 3: registrar_pkg (Registration Package)

### Implementation
- Created the registrar_pkg package specification and package body.
- Implemented enrollment management functionality.
- Implemented score recording and validation.
- Implemented GPA recalculation.
- Added private can_enroll and log_action procedures.
- Implemented package initialization and session tracking.
- Implemented session summary reporting.

### Testing and Verification
- Tested package initialization for the Fall 2024 session.
- Verified enrollment operations.
- Tested score recording and validation.
- Tested GPA recalculation.
- Tested session summary functionality.
- Confirmed that the package specification and package body compiled successfully with VALID status.

### Conclusion
The registration package was successfully implemented, compiled, and tested in Oracle SQL Developer.

## Phase 4: report_pkg (Reporting Package)

### Implementation
- Created the report_pkg package specification and package body.
- Implemented tuition calculation functions.
- Implemented the student_transcript procedure.
- Implemented the course_report procedure.
- Used explicit and parameterized cursors to retrieve course and enrollment information.

### Testing and Verification
- Verified that REPORT_PKG and its package body compiled successfully.
- Confirmed that both objects had VALID status.
- Tested tuition calculations for 10 students.
- Generated a student transcript for Alice Johnson (Student ID: 1001).
- Generated a course report for Computer Science.
- Generated a course report for all departments.
- Verified course seats left and grade distributions.
- Confirmed successful PL/SQL procedure execution.

### Conclusion
The reporting package was successfully implemented, compiled, and tested in Oracle SQL Developer.

## Phase 5: Integration Testing

### Implementation
- Created the integration test script (06_integration_test.sql).
- Tested registration package functionality.
- Tested enrollment acceptance and rejection.
- Tested course availability.
- Tested score recording and score validation.
- Tested GPA recalculation.
- Generated student transcripts and registration session summaries.
- Tested session reset functionality.
- Executed ROLLBACK to restore the database after testing.

### Testing and Verification
- Verified successful execution of integration tests.
- Confirmed invalid course and score rejection.
- Verified student enrollment and score records.
- Confirmed GPA recalculation.
- Verified student transcript generation.
- Confirmed registration session counters reset successfully.
- Verified that ENROLLMENTS returned to 75 rows after ROLLBACK.

### Conclusion
The integration tests were completed successfully, and the database was restored to its original state.

### README Question 4:
 explain why changing a package body does not force the objects that call 
the package to be recompiled, while changing its specification can. 

A package body contains the implementation of the procedures and functions, while the package specification contains their public declarations.

- Changing only the package body does not change the public interface, so dependent objects generally remain valid.
- Changing the package specification can change the public interface, causing dependent objects to become invalid and require recompilation.

### Conclusion
