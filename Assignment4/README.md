# PL/SQL Assignment 4 – AUCA Registrar Module

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Umwali Keza Kenia  
**Student ID:** 29079

## 1. Project Overview

The AUCA Registrar Module is an Oracle PL/SQL database application developed to support student registration and academic record management at AUCA.

The module helps the registrar manage student enrollment, validate and record assessment scores, calculate student GPAs, generate course reports, and maintain records of registrar activities.

It applies business rules to prevent invalid operations, including duplicate enrollment, enrollment by inactive students, exceeding course capacity, and registration in certain courses without meeting the required GPA.

The main functionalities include:

- **Student Enrollment Management:** Validates student and course eligibility before processing enrollment requests.
- **Score Validation and Recording:** Validates assessment scores and applies the required rounding and grading rules.
- **GPA Calculation:** Calculates student GPAs and supports individual and batch recalculation.
- **Course Reporting:** Generates reports containing course enrollment, capacity, average scores, and grade distributions.
- **Registrar Activity Logging:** Records successful operations and rejected requests for activity tracking.

## 2. Project Organisation

The project is organised into separate SQL scripts, with each file handling a specific phase of the assignment.

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Phase 0 – Database setup and baseline queries |
| `02_functions.sql` | Phase 1 – Helper functions |
| `03_procedures.sql` | Phase 2 – Core procedures |
| `04_batch_and_reports.sql` | Phase 3 – GPA batch processing and course reports |
| `05_registration_day_test.sql` | Phase 4 – Registration day integration test |
| `README.md` | Project documentation |
| `29079_Umwali_Keza_Kenia_assignment4.pdf` | Assignment report |

### Execution Order

The SQL scripts should be executed in numerical order because each phase depends on database objects created in the preceding phases.

1. Execute `01_setup_and_baseline.sql`.
2. Execute `02_functions.sql`.
3. Execute `03_procedures.sql`.
4. Execute `04_batch_and_reports.sql`.
5. Execute `05_registration_day_test.sql`.

The scripts should be executed using the appropriate Oracle database connection and schema containing the assignment tables.

## 3. Design Decisions

Several design decisions were made to ensure that the module is reusable, maintainable, and consistent with the assignment requirements.

### 3.1 Function Return Types

The `fn_can_enroll` function returns `VARCHAR2` instead of `BOOLEAN` because it is designed to be called directly from SQL SELECT statements.

Oracle PL/SQL BOOLEAN values cannot be returned directly as SQL query results in the database environment used for this assignment. Returning `VARCHAR2` allows the function to provide clear eligibility messages such as `OK`, `STUDENT NOT FOUND`, `STUDENT NOT ACTIVE`, `COURSE FULL`, and `GPA TOO LOW`.

### 3.2 Reusing Functions and Procedures

Existing functions and procedures are reused to avoid duplicating business logic.

For example, `fn_can_enroll` uses helper functions such as `fn_seats_left` to check enrollment eligibility. The enrollment procedure calls the eligibility function before processing a request. This approach keeps validation rules consistent and makes the code easier to maintain.

### 3.3 Transaction Management

Transaction control is handled by the calling program rather than inside individual functions and procedures.

The routines do not independently commit or roll back transactions. This allows the caller to decide whether database changes should be saved or undone.

For example, the Phase 4 integration test uses `ROLLBACK` to undo its test operations and preserve the original database records.

## 4. GPA Recalculation Comparison

The batch GPA recalculation procedure was tested using two different minimum graded-course requirements to observe how the parameter affects the number of students eligible for recalculation.

### 4.1 Recalculation Results

| Test | Students with changed GPA | Students with unchanged GPA |
|---|---:|---:|
| Default parameter (1 graded course) | 49 | 1 |
| Minimum of 3 graded courses | 5 | 1 |

The results show that more students qualified for recalculation when the default minimum of one graded course was used. Increasing the minimum to three graded courses reduced the number of eligible students.

### 4.2 Phase 0 GPA Consistency Check

The baseline GPA consistency query identified a difference between the stored GPA and the GPA calculated from the student's graded course results.

| Student | Stored GPA | Calculated GPA | Difference |
|---|---:|---:|---:|
| 1050 – Xander Morris | 3.00 | 3.62 | 0.62 |

This comparison demonstrates the importance of GPA consistency checks in identifying differences between stored academic records and calculated results.

## 5. Lessons Learned

Completing this assignment improved my understanding of Oracle PL/SQL and its application in academic database management.

The main lessons learned include:

- **Functions and Procedures:** Creating reusable database program units to organise application logic.
- **Parameters and Default Values:** Using `IN` and `OUT` parameters and default values to make routines flexible.
- **Business Rules:** Applying validation logic to control enrollment, course capacity, and assessment scores.
- **Cursor Processing:** Using cursors to process multiple records and perform batch operations.
- **Transaction Management:** Understanding how `COMMIT` and `ROLLBACK` control database changes.
- **Testing and Debugging:** Identifying errors, validating database objects, and testing successful and rejected operations.

## 6. Challenges Faced

During development, I encountered challenges that helped strengthen my practical PL/SQL skills.

- **Debugging SQL and PL/SQL Errors:** I learned to interpret error messages, identify problematic statements, and correct errors before executing scripts again.
- **GPA Recalculation:** Comparing stored and calculated GPAs helped me understand how graded assessment results affect student academic records.
- **Enrollment Validation:** Testing different scenarios helped verify that the system correctly rejects invalid enrollment requests.
- **Score Validation and Rounding:** I tested valid and invalid scores to confirm that the required score range and rounding rules were applied.
- **Database Object Integration:** Connecting functions, procedures, batch processing, and reporting helped me understand how separate database objects work together.

These challenges improved my confidence in developing, debugging, and testing database applications using Oracle PL/SQL.

## 7. Conclusion

The AUCA Registrar Module was successfully developed using Oracle PL/SQL. It provides functionality for student enrollment, score validation, GPA calculation, course reporting, and registrar activity logging.

The testing phases demonstrated that the implemented functions and procedures enforce the required business rules and work together correctly. The integration test also confirmed that transaction rollback can restore the database to its original state.

Overall, this assignment provided practical experience in PL/SQL programming, database validation, cursor processing, transaction management, and the development of reliable database applications.