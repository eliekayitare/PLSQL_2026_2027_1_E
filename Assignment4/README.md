

This project implements an AUCA Registrar Module using Oracle PL/SQL. The system manages student course registration, score recording, GPA calculation, course capacity monitoring, and registrar activity logging.

The implementation uses standalone PL/SQL functions and procedures  It follows the assignment requirements and applies transaction management to ensure that changes can be tested and rolled back when necessary.


The main objectives are to:

 Validate student and course information before enrollment.
 Prevent duplicate enrollments.
 Enforce course capacity restrictions.
 Apply GPA requirements for 500-level courses.
 Record and validate student scores.
 Calculate letter grades and student GPAs.
 Process GPA recalculations for multiple students.
 Generate course reports.
 Maintain an activity log of registrar operations.
 Test the complete registration process within a single transaction.



All Assignment 4 files are stored in the `Assignment4/` directory.

 File  Description 

`01_setup_and_baseline.sql` Creates the registrar log table and sequence and executes baseline queries. 
`02_functions.sql`  Contains helper functions for grade calculation, student names, course seats, student averages, and enrollment validation. 
`03_procedures.sql`  Contains procedures for logging, score rounding, enrollment, score recording, and GPA recalculation. 
 `04_batch_and_reports.sql`  Contains batch GPA recalculation and course reporting procedures. |
`05_registration_day_test.sql`  Performs integration testing of the complete registrar module.
 `20251SEN047_timee_niwe_assignment4.pdf`  Contains the project report and testing documentation. 



The system implements the following registrar business rules:

1. Only active students can enroll in courses.
2. A student cannot enroll in the same course more than once.
3. Active enrollments cannot exceed the maximum course capacity.
4. Students enrolling in 500-level courses must have a GPA of at least 3.00.
5. Scores must be between 0 and 100 and are rounded to the nearest 0.5.
6. Letter grades are assigned according to the following scale:

Score  Grade 

90 to 100 -A 
80 to 89.99 -B 
70 to 79.99 -C 
60 to 69.99 -D 
Below 60 -F 

7. GPA is calculated using graded courses only, divided by 25, and rounded to two decimal places, with a maximum of 4.00.
8. Registrar activities are recorded in `REGISTRAR_LOG`.
9. Transaction control remains with the calling script; module procedures and functions do not execute COMMIT or ROLLBACK.

Execution order

Run the SQL scripts in the following order using Oracle SQL Developer:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

The scripts are designed to be executed in sequence on the assignment database.

The integration test covers the following operations:

- Successful enrollment.
- Rejection of duplicate enrollment.
- Rejection of inactive students.
- Rejection of students with insufficient GPA.
- Rejection when a course is full.
- Handling of nonexistent students and courses.
- Score recording and rounding.
- Rejection of invalid scores.
- Handling of nonexistent enrollment records.
- Individual GPA recalculation.
- Batch GPA recalculation using different minimum graded-course requirements.
- Course reports for Computer Science, English, and all departments.
- Verification of registrar log records.
- Verification that database objects are valid.

The final integration test produced the expected results. The test transaction was rolled back, and the original database state was verified.
check the report for the final verification


conclusion

The AUCA Registrar Module demonstrates the use of Oracle PL/SQL functions, procedures, conditional statements, exception handling, and transaction management in a practical registration system.

The implementation covers the required business rules and was tested through individual operations, batch processing, reporting, and an integration test.