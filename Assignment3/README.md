 INSY 8311 – Database Development with PL/SQL

 Assignment 3: Cursors and Advanced Data Processing

 Group Assignment – PL/SQL Report

Student 1: Umuhoza Chanisse 
 
Student ID: 27769

Student 2: CYOMORO Bruce
  
Student ID: 29843

 1. Introduction

In this assignment, we apply SQL and PL/SQL concepts to retrieve, analyze, and manipulate data in an Oracle database. 
We work with student, course, enrollment, employee, and department records.

We demonstrate our understanding of SQL queries, implicit and explicit cursors, cursor attributes, parameterized cursors, 
cursor variables, cursor-based updates, loops, conditional statements, aggregate functions, and transaction control.

 2. Requirements

Before running our SQL script, we need:

- Oracle Database.

- Oracle SQL Developer.

- A valid database connection with permission to access the required tables.

- The database tables STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS.

- Sample records in these tables so that we can test the queries and reports.

 3. Steps to Run Our SQL Script

We can follow these steps to execute our assignment.

 Step 1: Open Oracle SQL Developer

We open Oracle SQL Developer on our computer.

 Step 2: Connect to the Database

We select our existing Oracle database connection and enter the correct username and password. 
We make sure that the connection is successful before proceeding.

 Step 3: Verify the Required Tables

We confirm that the required tables exist and contain the data needed by our script. 
We can use the following query to check the tables available to our database user:


SELECT table_name
FROM user_tables
ORDER BY table_name;


If the tables belong to another schema, we must connect with the appropriate account or have the required permissions.

 Step 4: Open the SQL File

We open our Assignment 3 .sql file in SQL Developer using File → Open, then select the saved SQL file.

 Step 5: Enable PL/SQL Output

Before running the PL/SQL tasks, we enable server output:


SET SERVEROUTPUT ON;


This allows us to see messages printed using DBMS_OUTPUT.PUT_LINE.

 Step 6: Run the Required Task

We locate the task we want to execute, such as A1, A2, B1, or G1.

- For A1, we run the SQL query using Run Statement (Ctrl + Enter) or Run Script (F5).

- For the PL/SQL tasks, we use Run Script (F5) to execute the block and display its output.

- We can execute one task at a time to make it easier to review the results.

 Step 7: Review the Output

We check the results in the SQL output or script output panel. We verify that the displayed records, 
calculated values, messages, and summary counts match the purpose of each task.

 Step 8: Check Transaction Changes

Some tasks demonstrate data manipulation and use ROLLBACK to undo their changes. 
We review the output and confirm the final database state where appropriate.


 4. Description of Our Assignment Tasks

Our assignment contains 11 tasks across seven sections, from A to G.

 Section A: Recap of Previous Chapters

A1 – Student Performance Ranking

We write a SQL query that lists students with at least one graded enrollment. We calculate the number of graded courses,
average score rounded to one decimal place, and highest score. We filter students whose average score is at least 85, rank them using RANK(), 
and order the results by rank.

A2 – Course Demand Analysis

We use a PL/SQL loop to process course IDs from 101 to 115. We calculate each course's enrollment count and fill rate, 
classify demand as low, moderate, or high, and display a summary of the demand categories.

 Section B: Implicit Cursors

B1 – SQL%ROWCOUNT and SQL%FOUND

We update eligible enrollment records to Completed and use implicit cursor attributes to determine whether records were updated and how many 
rows were affected. We then roll back the changes.

B2 – SQL%NOTFOUND

We test two enrollment deletion cases using student and course IDs. We use SQL%NOTFOUND to determine whether a matching enrollment was 
deleted and roll back the changes after each test.

 Section C: Explicit Cursors and Cursor Attributes

C1 – OPEN, FETCH, CLOSE with %ROWTYPE

We use an explicit cursor to retrieve students enrolled on September 1, 2024. We display student details, 
count the returned records, and calculate the cohort GPA summary.

C2 – Cursor Attributes

We use an explicit employee cursor ordered by salary. We demonstrate %ISOPEN, %ROWCOUNT, and %NOTFOUND, 
display up to five employees, and check the cursor's state before opening, after opening, and after closing it.

 Section D: Cursor FOR Loops and Cursors with Parameters

D1 – Course Roster

We use a parameterized cursor to retrieve students enrolled in selected courses.
We display each student's score and grade and calculate the number of enrolled students, number graded, and average graded score.

D2 – Staff Above Their Department Average

We calculate the average salary for each department. We then use a parameterized cursor to display employees earning more than 
their department's average salary and report how much their salaries exceed that average.

 Section E: Cursor Variables

E1 – One Cursor, Three Reports

We use a SYS_REFCURSOR to support three report types: honours students, students on probation, and new intake students. 
We select the report using the v_report variable, fetch and display its records, and print the number of rows returned.

To run a different report, we change the value of v_report to HONOURS, PROBATION, or NEW_INTAKE before executing the block.

 Section F: FOR UPDATE and WHERE CURRENT OF

F1 – Score Curve for Introduction to Programming

We use a cursor with FOR UPDATE to select eligible enrollment records for course 101. We increase each selected score by three points, 
limit the new score to a maximum of 100, recalculate the letter grade, and update the current row using WHERE CURRENT OF.
We display the changes and then roll them back.

 Section G: Combined Challenge

G1 – Computer Science Course Performance Report

We combine explicit cursors, parameterized cursors, loops, conditional statements, and aggregate calculations to generate a performance
report for Computer Science courses. We display enrollment statistics, graded counts, minimum and maximum scores, average scores, performance categories,
below-average students, and a final summary.

 5. SQL and PL/SQL Concepts We Use

In completing this assignment, we practice:

- SQL joins, common table expressions, aggregate functions, and window functions.

- PL/SQL variables, loops, IF statements, and CASE expressions.

- Implicit cursor attributes such as SQL%FOUND, SQL%NOTFOUND, and SQL%ROWCOUNT.

- Explicit cursor operations, including OPEN, FETCH, and CLOSE.

- Cursor attributes such as %ISOPEN, %ROWCOUNT, and %NOTFOUND.

- Parameterized cursors and cursor FOR loops.

- Cursor variables using SYS_REFCURSOR.

- Row locking and updates using FOR UPDATE and WHERE CURRENT OF.

- Transaction control using ROLLBACK.

- Report generation using DBMS_OUTPUT.PUT_LINE.


 6. Conclusion

Through this assignment, we strengthen our practical understanding of SQL and PL/SQL in Oracle Database. We learn how to retrieve and analyze data, 
use different cursor types, process records row by row, update data safely, and generate meaningful reports.

By completing these tasks together, we improve our database programming, problem-solving, testing, and teamwork skills.



Prepared by: Umuhoza Chanisse (27769) and CYOMORO Bruce (29843)  

Course: INSY 8311 – Database Development with PL/SQL 
 
Academic Year: 2026–2027
