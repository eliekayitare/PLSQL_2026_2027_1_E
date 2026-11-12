# PLSQL_2026_2027_1_E 

## Phase 1: Helper Functions

Created and tested five helper functions:

1. fn_letter_grade
2. fn_student_name
3. fn_seats_left
4. fn_student_average
5. fn_can_enroll

All five functions were tested using a SELECT statement with real database records.

### Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN

The function returns VARCHAR2 because it must provide readable results such as 'OK', 'STUDENT NOT FOUND', and 'COURSE FULL'.

In the Oracle SQL environment used for this assignment, a PL/SQL BOOLEAN function cannot be directly called in a SQL SELECT statement. Using VARCHAR2 allows the function to be called and tested directly in SQL.


If we tried to use a BOOLEAN-returning function in a SELECT statement, Oracle would reject the SQL statement because BOOLEAN is not supported as a SQL return type in the database environment used for this assignment.




## Phase 0: Setup and Baseline

Created the database structures and prepared the initial data for the assignment. The baseline check identified 50 active students, all with at least one graded course, while 6 had at least three graded courses. These results were used for comparison in Phase 3.

## Phase 1: Helper Functions

Created and tested five helper functions: `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, and `fn_can_enroll`. These functions handle grade calculation, student information, course capacity, student averages, and enrollment eligibility.

## Phase 2: Core Procedures

Created procedures for activity logging, score rounding, student enrollment, score recording, and GPA recalculation. All procedures were tested to verify that they performed their required operations correctly.

## Phase 3: Batch Processing and Reports

Created `pr_recalculate_all_gpas` to recalculate GPAs for eligible active students. The default test processed 50 students, with 49 GPAs changed and 1 unchanged. The minimum-three-graded-courses test processed 6 students, with all 6 unchanged.

Created `pr_course_report` using explicit and parameterized cursors to display course information, available seats, graded students, average scores, and grade distributions.

The Computer Science report returned 10 courses and 55 graded enrollments. The English report returned 1 course and 3 graded enrollments. The report for all departments returned 15 courses and 72 graded enrollments.

## Conclusion

All four phases were implemented and tested in Oracle SQL Developer. The SQL scripts are organized into separate files for easier management and verification.