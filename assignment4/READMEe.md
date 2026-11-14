AUCA Registrar Module – Assignment 4

This project is about building a student registration system using Oracle PL/SQL.
The system helps the registrar manage student registration, record marks, calculate GPA, check course capacity, create course reports, and keep records of registrar activities.
The main objectives are to:
Check student and course information before registration.

Prevent a student from registering for the same course twice.
Prevent registration when a course is full.
Check GPA requirements for 500-level courses.
Record and validate student marks.
Calculate grades and GPA.
Recalculate GPA for many students.
Create course reports.
Keep records of registration activities.
Test the system and undo test changes using ROLLBACK.

Project Files

All files are stored in the Assignment4/ folder.
01_setup_and_baseline.sql :Creates the log table and sequence and runs the first queries.	
02_functions.sql :Contains functions for grades, student names, available seats, averages, and enrollment checks.	
03_procedures.sql: Contains procedures for registration, score recording, logging, and GPA calculation.	
04_batch_and_reports.sql: Contains procedures for recalculating many GPAs and creating course reports.	
05_registration_day_test.sql: Tests the whole registration system.	
20251SEN047_timee_niwe_assignment4.pdf: Contains the project report and test results.	


The system follows these rules:

Only active students can register for courses.
A student cannot register for the same course twice.
A course cannot have more active enrollments than its maximum capacity.
Students registering for 500-level courses must have a GPA of at least 3.00.
Marks must be between 0 and 100 and are rounded to the nearest 0.5.
Grades are assigned as follows:
Marks	Grade
90–100	A
80–below 90 B
70–below 80 C
60–below 70 D
Below 60    F

GPA is calculated using courses with recorded grades. It is the average mark divided by 25, rounded to two decimal places, with a maximum of 4.00.
Registration activities are saved in REGISTRAR_LOG.
Functions and procedures do not use COMMIT or ROLLBACK. The main script controls the transaction.

Make sure each file runs successfully before moving to the next one.

The integration test checks whether the system can:

Register a student successfully.
Reject duplicate registration.
Reject inactive students.
Reject students with a low GPA.
Reject registration when a course is full.
Handle students or courses that do not exist.
Record marks and round them correctly.
Reject invalid marks.
Handle enrollment records that do not exist.
Recalculate student GPAs.
Recalculate GPAs for many students.
Create reports for Computer Science, English, and all departments.
Record activities in the log table.
Check that all required functions and procedures are valid.

The test ends with ROLLBACK to undo the test changes.

To Verification

check the following results:

The ENROLLMENTS table returns to 75 rows.
No test records remain in REGISTRAR_LOG.
All required functions and procedures have the status VALID.
The log counts match the expected results in the assignment.

These results must be confirmed using the actual output from Oracle SQL Developer before submitting the report.

IN conclusion the project shows how Oracle PL/SQL can be used to build a student registration system. 
The system checks registration rules, records marks, calculates grades and GPA, creates reports, and keeps activity records. 
The integration test checks that the main parts work together. 
Using ROLLBACK allows the test to be repeated without keeping the test changes in the database.

