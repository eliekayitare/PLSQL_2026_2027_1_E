
# AUCA Registrar Module – Assignment 4

**Course:** INSY 8311 – Database Development with PL/SQL
**Student Name:** Emerance Himbazwe
**Student ID:** 28769
**Project:** AUCA Registrar Module

---

## 1. Project Overview

The AUCA Registrar Module is a database application developed using Oracle PL/SQL to support student registration and academic record management.

The main purpose of this project is to implement database functions and procedures that manage course enrollment, score recording, grade assignment, GPA calculation, and registrar activity logging.

The module applies business rules to ensure that students meet enrollment requirements, courses do not exceed their available capacity, and scores are correctly recorded.

The project also demonstrates the use of PL/SQL functions, procedures, cursors, exception handling, SQL queries, and transaction management.

## 2. Project Structure

The project is organised into five SQL files, corresponding to the five assignment phases.

| File | Description |

| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence and executes baseline queries. |
| `02_functions.sql` | Implements the five helper functions used by the registrar module. |
| `03_procedures.sql` | Implements logging, score rounding, student enrollment, score recording, and GPA recalculation procedures. |
| `04_batch_and_reports.sql` | Implements batch GPA recalculation and course reporting. |
| `05_registration_day_test.sql` | Runs the registration day integration test and verifies transaction rollback. |

## 3. Implementation Phases

### Phase 0 – Setup and Baseline Queries

The first phase establishes the logging structure required by the registrar module.

The `REGISTRAR_LOG` table stores information about enrollment activities, rejected enrollment requests, score changes, rejected scores, and GPA updates.

The `REGISTRAR_LOG_SEQ` sequence generates unique log identifiers.

Three baseline queries were also implemented:

- Course capacity overview.
- GPA comparison between stored and calculated values.
- Identification of students waiting for grades.

These queries provide information about the existing database before the registrar procedures are executed.

### Phase 1 – Helper Functions

Five helper functions were implemented to centralise the registrar module's business logic.

| Function | Purpose |
| `fn_letter_grade` | Converts a numerical score into a letter grade. |
| `fn_student_name` | Retrieves a student's full name. |
| `fn_seats_left` | Calculates the remaining seats in a course. |
| `fn_student_average` | Calculates the average of a student's graded courses. |
| `fn_can_enroll` | Checks whether a student satisfies the enrollment requirements. |

The functions return values that can be reused by other procedures.

The enrollment validation function checks student existence, student status, course existence, duplicate enrollment, course capacity, and the GPA requirement for 500-level courses.

### Phase 2 – Core Procedures

Five procedures were implemented to perform the main registrar operations.

| Procedure | Purpose |
| `pr_log_action` | Records registrar activities in `REGISTRAR_LOG`. |
| `pr_round_score` | Rounds scores to the nearest 0.5. |
| `pr_enroll_student` | Validates and processes student enrollment requests. |
| `pr_record_score` | Validates scores, records them, and assigns letter grades. |
| `pr_recalculate_gpa` | Recalculates a student's GPA using graded enrollment records. |

The procedures reuse the helper functions from Phase 1 to avoid repeating business logic.

The logging procedure is also reused to maintain a record of successful and rejected operations.

### Phase 3 – Batch Processing and Reports

This phase introduces batch GPA processing and course reporting.

The `pr_recalculate_all_gpas` procedure processes active students who meet the minimum number of graded courses. It records how many students had their GPAs changed and how many remained unchanged.

The `pr_course_report` procedure generates reports for courses. It displays course information, instructor details, remaining seats, graded enrollment counts, average scores, and grade distributions.

The reporting procedure uses an explicit outer cursor and a parameterized inner cursor to process course enrollment records.

### Phase 4 – Registration Day Integration Test

The final phase tests how the registrar module works during a simulated registration day.

The integration test includes:

1. Changing the status of student 1049 to Suspended.
2. Reducing the capacity of course 115.
3. Processing seven enrollment requests.
4. Recording valid and invalid scores.
5. Recalculating GPAs for students 1001 and 1010.
6. Generating a Computer Science course report.
7. Checking registrar log counts.
8. Checking that the database functions and procedures are valid.
9. Rolling back the test transaction.
10. Verifying that the original enrollment records are restored and test log records are removed.

The test demonstrated how the procedures work together and how transaction rollback protects the original database records.

## 4. Design Decisions

### VARCHAR2 Instead of BOOLEAN

The helper functions return `VARCHAR2` values such as `OK`, `COURSE FULL`, and `STUDENT NOT ACTIVE`.

This approach was selected because PL/SQL BOOLEAN values cannot be directly returned and displayed in ordinary SQL SELECT statements.

Using `VARCHAR2` makes the function results easier to display in SQL queries and provides meaningful messages when enrollment requirements are not satisfied.

### Using %TYPE

The `%TYPE` attribute was used for parameters and variables that correspond to existing database columns.

This helps maintain consistency between PL/SQL declarations and the actual database column definitions.

It also reduces the need to manually repeat column data types.

### Reusing Functions and Procedures

The procedures reuse helper functions to centralise validation, grade assignment, score rounding, and GPA calculations.

For example, `pr_enroll_student` calls `fn_can_enroll` before inserting an enrollment record.

Similarly, `pr_record_score` uses `pr_round_score` and `fn_letter_grade` when processing scores.

The `pr_log_action` procedure is reused to record registrar activities consistently.

### Transaction Management

The procedures do not contain `COMMIT` or `ROLLBACK` statements.

Transaction control is handled by the calling script so that related operations can be tested and rolled back together when necessary.

## 5. Testing and Results

The project was tested using Oracle SQL Developer.

The functions and procedures were compiled and tested using SQL and PL/SQL anonymous blocks.

The testing covered:

- Letter grade assignment.
- Student name retrieval.
- Course seat availability.
- Student average calculation.
- Enrollment eligibility.
- Enrollment success and rejection.
- Score validation and rounding.
- GPA recalculation.
- Batch GPA processing.
- Course report generation.
- Registrar activity logging.
- Transaction rollback.

The score rounding test confirmed that a score of 87.3 was rounded to 87.5.

The registration day integration test also confirmed that the enrollment table returned to 75 records after rollback and that no test log records remained.

### Expected and Actual Results

Some actual results differed from the lecturer's expected results because the existing database records produced different outcomes.

For example:

- Student 1016 was successfully enrolled in course 110 because the student's GPA was 3.90, which satisfied the 500-level course requirement.
- Student 1020 was successfully enrolled in course 115 because the seat-counting function counted only Active enrollments, while the existing records had NULL statuses.
- The recalculated GPAs differed from the expected values because the stored GPA values and existing graded enrollment records in the database were different.
- The registrar log counts reflected the successful and rejected operations that actually occurred.

These differences were documented using the actual test results rather than changing the program to force the expected values.

## 6. Challenges and Lessons Learned

During this project, I learned how to use Oracle PL/SQL functions and procedures to organise database operations.

I also learned how to:

- Apply business rules during student enrollment.
- Use functions to reuse database calculations.
- Use procedures to perform database modifications.
- Handle exceptions such as missing students, courses, and enrollment records.
- Use explicit and parameterized cursors.
- Generate reports using cursor processing.
- Record database activities using a logging table.
- Use `%TYPE` to maintain consistent data types.
- Manage transactions using `ROLLBACK`.
- Test database objects and interpret Oracle compilation messages.

One important lesson was that actual database results depend on the data available in the database. Therefore, it is important to investigate differences between expected and actual results before deciding whether the code needs correction.

## 7. Execution Order

The SQL scripts should be executed in the following order:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

