# PLSQL_2026_2027_1_E 

# SQL and PL/SQL Coursework Project

# Project Description

This project contains SQL queries and PL/SQL blocks for managing student enrollments, analyzing course performance, processing employee salaries, and practicing cursor operations in an Oracle database.

# Requirements

- Oracle Database
- Oracle SQL Developer or another Oracle-compatible SQL environment
- The project database tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`

# QA1: Student Performance Ranking

- Purpose: Identify and rank students whose average graded-course score is at least 85.
- Method: Uses SQL joins, aggregate functions, `GROUP BY`, `HAVING`, and the analytic function `RANK()`.
- Result count: [Replace with the actual number of students returned by the query.]
- Sorting: Students are ranked from highest to lowest average score.

# QA2: Course Demand Analysis

The numeric `FOR` loop executes two `SELECT INTO` queries for each course: one to retrieve the course details and another to count enrolled students.This results in 30 queries for 15 courses. A cursor over a single query using a `LEFT JOIN`, `GROUP BY`, and `COUNT()` would perform the same work more efficiently by retrieving all course details and enrollment counts together, reducing repeated database queries.



# Steps to Write and Execute the SQL Scripts

# Step 1: Set Up the Database

1. Open Oracle SQL Developer.
2. Connect to your Oracle database using your username and password.
3. Open the SQL worksheet for your database connection.

# Step 2: Create the SQL File

1. Create a folder for your coursework project.
2. Create a file named `assignment3.sql`.
3. Open the file in Oracle SQL Developer or a code editor.
4. Write your SQL queries and PL/SQL blocks in the file.
5. Add a comment above each solution explaining what the code does.


# Step 3: Follow the Assignment Order

Write and organize the solutions using the following order:

1. A1: Student performance ranking using SQL aggregate functions and `RANK()`.
2. A2: Course demand analysis using a numeric `FOR` loop, `SELECT INTO`, `%TYPE`, `CASE`, and `IF`.
3. B1: Updating graded Mathematics enrollments using `SQL%FOUND` and `SQL%ROWCOUNT`.
4. B2: Deleting a matching enrollment using `SQL%NOTFOUND`.
5. C1: Student cohort report using `OPEN`, `FETCH`, `CLOSE`, and `%ROWTYPE`.
6. C2: Top-five employee report using cursor attributes.
7. D1: Course rosters using a parameterized cursor.
8. D2: Employees earning above their department's average salary.
9. E1: Student reports using `SYS_REFCURSOR`.
10. F1: Course 101 score curve using `FOR UPDATE` and `WHERE CURRENT OF`.
11. G1: Computer Science course performance report using nested cursors and PL/SQL collections.

# Step 4: Enable Output

Before executing PL/SQL blocks, enable output:

`sql
SET SERVEROUTPUT ON;
`

# Step 5: Execute the Scripts

1. Open `assignment3.sql` in Oracle SQL Developer.
2. Select a single query or PL/SQL block to test it independently.
3. Use Run Script (F5) when executing scripts containing `SET SERVEROUTPUT ON` and PL/SQL blocks terminated by `/`.
4. Review the output and check for compilation or execution errors.
5. Correct any errors before proceeding to the next question.

# Step 6: Verify the Results

- For B1, B2, and F1, confirm that `ROLLBACK` restores the affected data.
- For E1, run all four report types and save the output.
- For G1, confirm that every Computer Science course is included and the final summary is displayed.

# Step 7: Prepare the PDF Report

1. Execute the required scripts in Oracle SQL Developer.
2. Copy the output for each question.
3. Include the question title, SQL/PLSQL code, and relevant output in your report.
4. Include all four E1 outputs, as required.
5. Review the document for missing questions and save it as a PDF.
