 AUCA REGISTRAR MANAGEMENT MODULE

 PL/SQL Assignment 4

Student Name: Umuhoza Chanisse
  
Student ID: 27769
  
Course: PL/SQL
  
Project: Registrar Management Module



 1. Project Overview

In this assignment, I developed a Registrar Management Module using Oracle PL/SQL. The purpose of my project was to help the Registrar's Office manage
 student enrollments, scores, grades, and GPA calculations more efficiently.

I developed stored functions and procedures to enforce the university's business rules and reduce errors that can happen when database records are 
managed manually.

My module checks whether students are eligible to enroll in courses, prevents duplicate enrollments, checks course capacity, validates scores, 
calculates GPAs, and records important activities in a logging table.

I divided my work into five phases, starting with database setup and baseline queries and ending with a complete registration day integration test.

 2. Project Organization

I organized my project into five SQL scripts so that each phase could be executed in the correct order.

 File  


01_setup_and_baseline.sql : I created the REGISTRAR_LOG table and its sequence, then wrote three baseline SQL queries. 

02_functions.sql I created five helper functions for grade calculation, student names, available seats, student averages, and enrollment validation. 

03_procedures.sql : I created five core procedures for logging activities, rounding scores, enrolling students, recording scores, and recalculating GPAs. 

04_batch_and_reports.sql : I created two procedures using cursors for batch GPA recalculation and course reporting. 

05_registration_day_test.sql : I created an integration test to simulate registration activities and verify the complete module. 

README.md : This file describes my project, design decisions, testing, lessons, and challenges.

27769_chanisse_umuhoza_assignment4.pdf : | My PDF report containing the SQL code and test output screenshots. 

 3. Business Rules Implemented

During development, I implemented the nine business rules provided in the assignment instructions.

R1 – Student Status: I made sure that only students with Active status can enroll in courses.

R2 – Duplicate Enrollment: I prevented students from enrolling more than once in the same course.

R3 – Course Capacity: I checked the number of active enrollments to prevent courses from exceeding their maximum capacity.

R4 – GPA Requirement: I checked that students enrolling in 500-level courses have a GPA of at least 3.0.

R5 – Score Validation and Rounding: I validated scores to ensure they are between 0 and 100 and rounded them to the nearest 0.5.

R6 – Letter Grades: I converted numerical scores into letter grades A, B, C, D, or F.

R7 – GPA Calculation: I calculated student GPAs using the average of graded scores divided by 25, rounded to two decimal places and limited to 
a maximum of 4.00.

R8 – Activity Logging: I recorded enrollment activities, rejected requests, score changes, and GPA changes in REGISTRAR_LOG.

R9 – Transaction Management: I ensured that my functions and procedures do not COMMIT or ROLLBACK transactions. The calling program controls the transaction.

 4. Functions and Procedures Developed

 4.1 Helper Functions

I created five helper functions to perform reusable calculations and validations.

1. fn_letter_grade – I used this function to convert numerical scores into letter grades.

2. fn_student_name – I used it to retrieve a student's full name and return 'Unknown student' when the student does not exist.

3. fn_seats_left – I used it to calculate the number of available seats in a course.

4. fn_student_average – I used it to calculate the average score of a student's graded courses.

5. fn_can_enroll – I used it to check enrollment eligibility and return either 'OK' or the first rejection reason.

 4.2 Core Procedures

I developed five core procedures to manage the main registrar activities.

1. pr_log_action – I used this procedure to record activities in REGISTRAR_LOG.

2. pr_round_score – I used it to round scores to the nearest 0.5 using an IN OUT parameter.

3. pr_enroll_student – I used it to validate enrollment requests, enroll eligible students, and log successful or rejected requests.

4. pr_record_score – I used it to validate scores, round them, assign letter grades, update enrollment records, and log the results.

5. pr_recalculate_gpa – I used it to calculate and update student GPAs and record GPA changes.

 4.3 Batch Processing and Reports

I created two additional procedures using cursors.

- pr_recalculate_all_gpas – I used a cursor FOR loop to process Active students who have the required minimum number of graded courses. 
I also counted how many GPAs changed and how many remained unchanged.

- pr_course_report – I used an explicit outer cursor and a parameterized inner cursor to generate course reports. 
The report displays course information, available seats, the number of graded enrollments, average scores, grade distribution, and department totals.

 5. Design Decisions

During the development of my module, I made several design decisions to make the code reusable and easier to manage.

 5.1 Why I Used VARCHAR2 Instead of BOOLEAN

I made fn_can_enroll return VARCHAR2 because I needed the function to communicate different enrollment results, such as OK, STUDENT NOT ACTIVE,
 ALREADY ENROLLED, and COURSE FULL.

I also wanted to call the function from SQL SELECT statements. Oracle SQL does not support directly returning a PL/SQL BOOLEAN value in a SELECT statement.
 Using VARCHAR2 allowed me to return readable messages that could also be used by other procedures.

 5.2 Reusing Procedures and Functions

I reused my helper functions and procedures instead of repeating the same logic in different places.

For example, I called fn_seats_left when checking course capacity and used pr_log_action in other procedures to record activities. 
This helped me keep the code organized and avoid duplicating the logging logic.

 5.3 Using Different Parameter Modes

I used IN parameters to pass values into functions and procedures, OUT parameters to return results such as messages and GPA values, 
and an IN OUT parameter in pr_round_score to receive a score and return its rounded value through the same parameter.

 5.4 Transaction Management

I ended my Phase 4 integration test with ROLLBACK. This allowed me to test enrollment requests, score changes, and GPA updates 
without keeping the temporary changes in the database. It also allowed me to verify that the original enrollment count was restored.

 6. Testing and Verification

I tested the functions and procedures after creating them to check whether they produced the expected results.

I tested the helper functions using SELECT statements and real database records. I also tested the procedures using anonymous PL/SQL blocks 
and DBMS_OUTPUT to display their results.

For Phase 3, I tested pr_recalculate_all_gpas using both its default parameter and named notation with a minimum of three graded courses. 
I also tested pr_course_report using positional notation for Computer Science, named notation for English, and no argument to display all departments.

 6.1 Phase 4 Integration Test Results

I used the Phase 4 script to simulate a complete registration day. I tested successful and rejected enrollment requests, valid and invalid scores,
 GPA recalculations, course reporting, activity logging, and transaction rollback.




 6.2 Differences in Actual Results

During my integration test, I used some student IDs that were different from the IDs in the lecturer's expected-results table. 
I recorded the actual IDs and results from my database in my report.

I also observed a difference in the initial GPA for Alice Johnson. The expected initial GPA was 3.80, but the actual GPA stored in my database was 3.53. 
After recalculation, it became 3.57. I reported the actual database values rather than changing them to match the expected output.

 7. Lessons Learned

Through this assignment, I improved my understanding of Oracle PL/SQL and how stored functions and procedures can be used to manage database operations.

I learned how to create reusable functions and procedures, use IN, OUT, and IN OUT parameters, and call functions from SQL statements.

I also improved my understanding of conditional statements, loops, explicit cursors, parameterized cursors, and transaction management.

Another important lesson I learned was the importance of validating data before inserting or updating database records. I also understood why 
logging is important because it helps track the activities performed in a database.

Working on the integration test helped me understand how different functions and procedures can work together in one complete database application.

 8. Challenges Faced

During this assignment, I experienced challenges while developing and testing the different phases.

One of the challenges was testing enrollment requests because I had to make sure that each business rule was checked correctly and that the system 
returned the correct rejection message.

I also had to pay attention to the actual student IDs and database values when comparing my results with the lecturer's expected results. 
This helped me understand the importance of checking the existing database records before interpreting test output.

Another challenge was working with cursors in Phase 3, especially when generating reports for different departments and calculating grade distributions.

During Phase 4, I had to verify several operations together, including enrollment, score recording, GPA recalculation, logging, and rollback. 
This required me to check the output of each step carefully.

 9. Conclusion

In conclusion, I successfully developed the Registrar Management Module using Oracle PL/SQL. Through the five phases, I applied SQL queries, 
stored functions, procedures, parameter modes, conditional statements, loops, cursors, and transaction management.

The module provides a structured way to validate student enrollments, record scores, calculate GPAs, generate course reports, and track registrar 
activities.

The integration test helped me verify the different operations and confirm that ROLLBACK restored the database to its original enrollment count and 
removed the test log records.

This assignment gave me practical experience in developing database program units and applying business rules to solve a real-world database management 
problem.


  10.Author

Umuhoza Chanisse

Student ID: 27769