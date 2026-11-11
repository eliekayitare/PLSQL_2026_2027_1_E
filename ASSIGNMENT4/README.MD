NAME:UMUTONIWASE sonia
REGno:20251IMA013
                   README


1. Introduction

This project is about developing a Registrar Module using PL/SQL in Oracle Database. The module helps manage student course registration, record student scores, calculate GPAs and generate course reports.

The main purpose of this assignment is to use functions, procedures, cursors and exception handling to perform different activities in the university registration system.

 2. Project Organisation

The project is organised into five SQL files. Each file contains the code and tests for a different phase of the assignment.

- 01_setup_and_baseline.sql – Phase 0: Creates the REGISTRAR_LOG table and its sequence. It also contains the baseline queries used to check course capacity, student GPAs and students waiting for grades.

- 02_functions.sql – Phase 1: Contains five functions used to check student information, calculate grades, check available seats, calculate average scores and determine whether a student can enroll in a course.

- 03_procedures.sql – Phase 2: Contains procedures for logging activities, rounding scores, enrolling students, recording scores and recalculating student GPAs.

- 04_batch_and_reports.sql – Phase 3: Contains procedures for recalculating GPAs for multiple students and generating course reports for selected departments or all departments.

- 05_registration_day_test.sql – Phase 4: Contains the final tests used to check how the different functions and procedures work together.

 3. Design Decisions

During the development of this module, I made some design decisions to make the program easier to use and understand.

1. Using VARCHAR2 instead of BOOLEAN

The `fn_can_enroll` function returns VARCHAR2 instead of BOOLEAN because it needs to return different messages such as 'OK', 'STUDENT NOT FOUND', 'COURSE FULL' and 'GPA TOO LOW'. VARCHAR2 also makes the result easier to display and use in SQL queries.

2. Using Functions for Reusable Operations

I created functions for operations such as checking letter grades, student names, available seats and average scores. This helps avoid writing the same code many times.

3. Using Procedures to Perform Actions

Procedures are used for activities that change information in the database, such as enrolling students, recording scores and updating GPAs.

4. Using REGISTRAR_LOG

The REGISTRAR_LOG table is used to keep records of important activities. It stores the action performed, student ID, course ID, details, database user and date.

5. Using Cursors

Cursors are used to process multiple records. For example, they help recalculate GPAs for different students and generate reports for different courses.

6. Using Exception Handling

Exception handling is used to manage situations such as a student who does not exist or an enrollment record that cannot be found. This helps the program return understandable messages instead of stopping unexpectedly.

 4. Lessons Learned

While working on this assignment, I learned several things:

- How to create and use PL/SQL functions and procedures.
- How to use IN, OUT and IN OUT parameters.
- How to use cursors to process multiple records.
- How to use SELECT INTO to retrieve information from database tables.
- How to use IF statements and CASE statements to make decisions.
- How to use exception handling to manage errors.
- How to use sequences to generate unique IDs.
- How to update student scores and calculate GPAs.
- How to use ROLLBACK to undo temporary test changes.
- How to test database programs and check their results.

 5. Challenges Faced

During the development of this assignment, I faced some challenges.

- I had difficulties understanding how some functions and procedures work together.
- I faced some errors when testing enrollment IDs that were different from the example IDs in the assignment.
- I had to check the database tables to find the correct enrollment IDs before testing score updates.
- I also faced challenges when working with cursors and displaying course reports.
- During testing, I identified an issue with checking 500-level courses because the course code starts with letters, for example CS501. This requires checking the numeric part of the course code correctly.

These challenges helped me understand the importance of testing each part of a program and checking the database structure before using it.

 6. Conclusion

This assignment helped me improve my understanding of PL/SQL and how functions and procedures can be used to manage database activities.

The Registrar Module brings together student registration, score management, GPA calculation, activity logging and course reporting.

Through this project, I gained more practical experience in writing, testing and correcting PL/SQL programs.