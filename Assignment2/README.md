INSY 8311 – Database Development with PL/SQL

Assignment 2: PL/SQL Fundamentals

Student: Umuhoza Chanisse
  
Student ID: 27769
  



 1. Assignment Overview

In this assignment, I practiced PL/SQL fundamentals using the university database schema. 
I worked with variables, %TYPE, %ROWTYPE, DBMS_OUTPUT, conditional statements, CASE statements, loops, cursors, and plain SQL.

I used the existing database tables:

- STUDENTS

- COURSES

- ENROLLMENTS

- EMPLOYEES

- DEPARTMENTS

The assignment is organized into Sections A to G.



 2. Approach I Used

I started by reviewing the existing database tables and the data from Assignment 1,
 so that I could understand the columns and relationships before writing my queries and PL/SQL blocks.

I completed the assignment section by section:

1. I started with the SQL recap in Section A.

2. I practiced variable declarations, %TYPE, %ROWTYPE, and DBMS_OUTPUT in Section B.

3. I used IF, ELSIF, and ELSE conditions in Section C.

4. I used CASE statements and expressions in Section D.

5. I practiced different types of loops and cursor processing in Section E.

6. I combined several PL/SQL concepts in the Employee Profile Report in Section F.

7. I finished with the plain SQL salary report in Section G.

After writing each query or PL/SQL block, I ran it in Oracle SQL Developer and checked the output. When I encountered an error, 
I reviewed the code and the database records, corrected the problem, and tested it again.

Finally, I included every query and PL/SQL block together with its output screenshot in the PDF report.



 3. How I Ran the SQL File

 Step 1: Open Oracle SQL Developer

I opened Oracle SQL Developer and connected to my Oracle database.

 Step 2: Open the SQL File

I opened:

Assignment2/27769_chanisse_umuhoza_assignment2.sql


 Step 3: Enable DBMS Output

For the PL/SQL blocks that use DBMS_OUTPUT, I opened the DBMS Output panel and enabled it for my database connection.

 Step 4: Run the SQL File

I used Run Script (F5) in Oracle SQL Developer to execute the SQL statements and PL/SQL blocks.

 Step 5: Check the Results

I checked the query results in the results panel and the PL/SQL output in the DBMS Output panel.

I ran the tasks in the following order:

- Section A: A1(a), A1(b)

- Section B: B1, B2, B3

- Section C: C1, C2, C3

- Section D: D1, D2, D3

- Section E: E1, E2, E3

- Section F: F1

- Section G: G1



 4. Challenges I Faced

One challenge I faced was working with existing database records that did not always match the example IDs specified in some tasks.
 I had to check the actual data in my database and make sure that my PL/SQL blocks worked correctly with the available records.

Another challenge was understanding how different PL/SQL features work together, especially when using variables, %ROWTYPE, cursors, loops, conditions, 
and DBMS_OUTPUT in the same block.

I also faced situations where a PL/SQL block did not produce the expected result. I solved these problems by checking the database records, 
reviewing the conditions in my code, and testing the block again.

The debugging process helped me understand that successful PL/SQL programming requires both correct syntax and an understanding of the data being processed.



 5. Lessons I Learned

Through this assignment, I learned how to declare and use variables in PL/SQL and how %TYPE can be used to match a variable's data type with a table column.

I also learned how %ROWTYPE can store a complete row from a table, which makes it useful when several columns from the same record are needed.

I improved my understanding of IF, ELSIF, ELSE, and CASE statements for making decisions in PL/SQL.

I learned how different loops work, including basic LOOP, WHILE, and FOR loops.
 I also learned how explicit cursors can be used to process multiple records one at a time.

Another important lesson was the use of DBMS_OUTPUT to display information while testing PL/SQL blocks.

Most importantly, I learned how to combine different PL/SQL concepts to solve a larger database problem instead of using each concept separately.


 6. Database Concepts Used

During the assignment, I used:

- SQL SELECT statements
- JOIN
- GROUP BY
- HAVING
- Aggregate functions such as COUNT, SUM, AVG, and MAX
- Correlated subqueries
- NVL
- PL/SQL variables
- %TYPE
- %ROWTYPE
- SELECT INTO
- DBMS_OUTPUT
- IF / ELSIF / ELSE
- CASE
- Basic LOOP
- WHILE loop
- FOR loop
- Explicit cursor
- MONTHS_BETWEEN
- EXTRACT
- Conditional calculations



 7. Repository Files

The Assignment2 folder contains:


Assignment2

- 27769_chanisse_umuhoza_assignment2.sql

-27769_chanisse_umuhoza_assignment2.pdf

-README.md


The SQL file contains all the queries and PL/SQL blocks I wrote.

The PDF report contains every query and PL/SQL block together with a screenshot of its output.

This README explains my approach, the challenges I faced, the lessons I learned, and how I ran the SQL file.



 8. Author

 Umuhoza Chanisse

 Student ID: 27769