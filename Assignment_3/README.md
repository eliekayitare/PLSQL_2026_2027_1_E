# PLSQL_2026_2027_1_E 

# PL/SQL ASSIGNMENT 3

## 1. PrOject Description

This project contains SQL and PL/SQL Solutions for Databasse Development Assignment 3. it demonstrates hoz to retrieve,process,analyse,and report data using Oracle SQL and PL/SQL.
The assignment covers SQL queries, Conditional Statements, loops,cursor attributes, explicit cursors,Parameterized cursors, 'SYS_REFCURSOR' ,and transaction control.

## 2. Group Members 

--ISIMBI KABERA Ghislaine(28036)
-- HIRWA Joshua(28324)
GROUP E
-- Elie KAYITARE

## 3. Requirements

Before running the SQL file, ensure that you have:
-Oracle Database installed and running.
-Oracle SQL Developer Installed.
-Access to the database schema and tables provided.
The Assignment SQL file Downloqded to your computer.

The database must contain the tables required by the assignment, including "STUDENTS","COURSES","EMPLOYEES", and DEPARTMENTS.

 ## 4. Steps to Set Up the Database

1.Start Oracle Database and open Oracle SQL Developer.
2.Create or select a database connection using the credentials provided for your Oracle database.
3.Connect to the appropriate database schema.
4.If the lecturer's tables have not yet been created, open and execute the lecturer-provided database setup SQL script first.
5.Confirm that the required tables exist in the connected schema before running the assignment.

**Note:** Do not recreate the tables if they already exist and contain the lecturer's sample data.

## 5. Steps to Run the Assignment SQL File

1.Download or clone the assignment repository from GitHub.
2.Open Oracle SQL Developer.
3.Connect to the correct database schema.
4.Select **File → Open** and locate the assignment ".sql"file.
5.Review the script to ensure that it contains the required assignment tasks.
6.Click **Run Script** or press **F5** to execute the script.
7.Open the **Script Output** panel to view the results printed by the PL/SQL blocks.
8.If necessary, enable DBMS Output and associate it with the active database connection.
9.Check the output of each task and compare it with the expected results recorded in the assignment report.

**Important:** Use **F5 (Run Script)** rather than executing only the current statement, because the file contains multiple SQL statements and PL/SQL blocks.

## 6. Description of the Assignment Tasks

### Task A: SQL Queries and Course Demand Analysis

-A1: Identifies students with an average score of 85 or above, calculates their average and highest scores, and ranks them.
-A2: Analyses course demand by calculating enrolment fill rates and classifying courses as having low, moderate, or high demand.

### Task B: Implicit SQL Cursor Attributes

-- B1:Uses `SQL%FOUND` and `SQL%ROWCOUNT` to check whether an update affected rows and count the affected records.
--B2:Uses `SQL%NOTFOUND` to determine whether a DELETE operation found a matching enrolment.

### Task C: Explicit Cursors
--C1:Uses the "OPEN", "FETCH", and "CLOSE" cursor operations to retrieve student details and calculate the cohort's average GPA.
--C2: Uses cursor attributes such as "%ISOPEN", "%ROWCOUNT", and `%NOTFOUND` to examine cursor behaviour and retrieve the five highest-paid employees.

### Task D: Parameterized Cursors

-- **D1:** Generates course rosters showing enrolled students, scores, grades, and average graded scores.
-- **D2:** Calculates departmental average salaries and identifies employees earning above their department's average.

### Task E: REF CURSOR Reports

-- 1:Uses 'SYS_REFCURSOR' to generate one of three student reports: "HONOURS", "PROBATION", or "NEW_INTAKE".

To test another report, change the value of "v_report" in the SQL block to the required report name before execution.

### Task F: Updating Scores Using a Cursor

-- F1:Uses a `FOR UPDATE` cursor to increase eligible scores in course 101, recalculate grades, and demonstrate transaction rollback.

### Task G: Course Performance Report

-- G1:Analyses Computer Science courses by calculating enrolment statistics, graded scores, minimum and maximum scores, average scores, performance classifications, and students scoring below the course average.

## 7. How to Verify the Results

After executing the SQL file:

1.Check the Script Output panel for the output of each PL/SQL block.
2.Confirm that each task executes successfully.
3.Review the printed student details, course statistics, employee salaries, and report summaries.
4.Compare the results with the screenshots and explanations in the assignment report.
5.If an error occurs, check the database connection, table names, column names, and whether the required sample data has been loaded.

Some tasks use "ROLLBACK" to undo temporary changes. This is intentional and allows the assignment to demonstrate update and delete operations without permanently changing the tested data.

## 8. Technologies Used

-Oracle Database
-Oracle SQL Developer
-SQL
-PL/SQL

## 9. Learning Outcomes

Through this assignment, we practised retrieving and analysing database records, using conditional statements and loops, working with different types of cursors, applying SQL cursor attributes, generating reports, handling exceptions, and controlling database transactions.

## 10. Conclusion

This assignment demonstrates practical applications of SQL and PL/SQL in database development. The scripts can be executed in Oracle SQL Developer using the appropriate database connection and the tables provided by the lecturer. The accompanying report documents the purpose of the tasks and the observed execution results.
