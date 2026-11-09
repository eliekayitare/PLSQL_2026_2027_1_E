Assignment 4 – AUCA Registrar Module

Course: Database Development with PL/SQL
 Name: Uwanyana Ornella
 ID: 29204


1. Introduction

This assignment is about creating a simple registrar system using Oracle PL/SQL
The system helps manage student registration, courses, marks, grades and GPA


2. Files in my Assignment

My Assignment4 folder contains these notepad files:

1.setup_and_baseline.sql : Used to prepare the database and check the existing data

2.functions.sql : Contains functions used to check student names, grades, available seats and enrollment

3.procedures.sql : Contains procedures for enrolling students, recording marks and calculating GPA

4:batch_and_reports.sql : Used to calculate GPA for several students and display course reports

5.registration_day_test.sql : Used to test the system



3. What I Worked On

In this assignment, I worked on:

Checking whether a student is allowed to register for a course.

Preventing students from registering for the same course twice.

Checking the number of available seats.

Recording students' marks and assigning grades.

Calculating students' GPA.

Keeping records of activities in the registrar log.

Preparing reports for courses and departments.



4. How I Run the Files

I used Oracle SQL Developer to write and run the SQL scripts.

The files should be run in this order:

1.setup_and_baseline.sql

2.functions.sql

3.procedures.sql

4.batch_and_reports.sql

5_registration_day_test.sql

And what I learn is that The setup file should not be run again if the required tables and sequences already exist.


5. Testing

I tested the system using student ID 1010 (Jack Anderson) and course ID 103 (CS202).

The tests showed that:

The student was enrolled successfully.

A second registration for the same course was rejected.

A score of 91 was recorded and grade A was assigned.

The student's GPA changed from 2.80 to 3.64.

The registrar log recorded the activities.

The test changes were cancelled using ROLLBACK.

The tests completed successfully.



6. Conclusion

Through this assignment, I practised using PL/SQL functions, procedures, cursors and transactions 
I also learned how to manage student registration, marks and GPA using database procedures.
