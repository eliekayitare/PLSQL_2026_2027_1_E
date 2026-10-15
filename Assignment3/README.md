INSY 8311 – Database Development with PL/SQL
Assignment 3
Institution: Adventist University of Central Africa (AUCA)
Department: Software Engineering
Group Members
- SHEMA CEDRIC — Student ID: 29545
- MUTIMURA DANNY — Student ID: 29643

--README.md

1. Overview
This task shows SQL queries and PL/SQL cursor operations with the help of the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables. This script assumes that all of these tables and their contents are already available.

2. Tasks Performed
- A1: Rank students who have an average score in the graded courses at least 85.
- A2: Calculate fill rates for courses and determine course demand.
- B1–B2: Illustrate the usage of the UPDATE and DELETE commands, cursor attributes, and ROLLBACK.
- C1–C2: Use explicit cursors to display GPAs of the students and most paid employees.
- D1–D2: Generate rosters of courses and employees who earn more than their departments' average.
- E1: Generate student reports for HONOURS, PROBATION, and NEW_INTAKE statuses.
- F1: Apply a score adjustment to eligible course 101 enrollements, calculate grades, and rollback the changes.
- G1: Generate the Computer Science course performance and find the students who scored less than course averages.

3. Major Topics
Joins and aggregations in SQL; RANK(); PL/SQL variables, conditions, and loops; implicit and explicit cursors; parameterized cursors; SYS_REFCURSOR; %TYPE and %ROWTYPE; FOR UPDATE and WHERE CURRENT OF; associative arrays; transaction control.

4. Requirements and How to Execute
Oracle Database with required tables/data along with SQL Developer, SQL*Plus or SQLcl.
 a. Connect to proper schema, for instance:
   CONNECT student_user/password@localhost:1521/XEPDB1;
 b. Turn output on if necessary:
   SET SERVEROUTPUT ON;
 c. Open 29545_29643_Assignment3.sql and execute it as a script using Run Script (F5) in SQL Developer.
Use your own credentials to connect to the database. No real passwords should be committed to GitHub.
 d. Significant Information
- This script does not create any tables or inserts any data as an example.
- For task A2, courses with IDs 101-115 are expected to be present.
- Task E1 works with HONOURS (GPA >= 3.7), PROBATION (GPA < 3.0), and NEW_INTAKE (enrollment_date >= 2024-09-01).
- Tasks B1, B2, and F1 utilize ROLLBACK command; hence, none of their results is stored in the database.
- Results are dependent on your data. You need to turn on the output of the script to get any messages from PL/SQL.

6. Debugging
Ensure that the tables/columns exist in your schema; if there is no output generated, make sure SERVEROUTPUT is on and Script Output is selected. If there are no rows returned for an operation, check your data and filters.