 INSY 8311 - Assignment 2

 Student Information
Name: Dukuze Hubert Tobi
Student ID: 29673
Course: INSY 8311 - Database Development with PL/SQL
Assignment: Assignment 2 - PL/SQL Fundamentals

.Description

This assignment focuses on PL/SQL fundamentals, including variables, conditions, CASE statements, loops, and SQL queries. The tasks were implemented using the provided Oracle database schema.

.Database Environment

Database: Oracle Database
Schema: XEPDB1
Tool Used: Oracle SQL Developer

.Tasks Completed

* A1 - SQL Recap
* B1 - Variables and DBMS_OUTPUT
* B2 - SELECT INTO and %TYPE
* B3 - %ROWTYPE
* C1 - Employee Commission Checker
* C2 - Course Availability
* C3 - Student Age Check
* D1 - Score to Grade Conversion
* D2 - Department Building and Funding
* D3 - Employee Rank and Promotion Eligibility
* E1 - Basic LOOP
* E2 - WHILE LOOP
* E3 - FOR LOOP
* F1 - Combined Challenge
* G1 - SQL Salary Report

.Testing

I tested the SQL queries and PL/SQL blocks in Oracle SQL Developer using the provided database schema. Before testing the PL/SQL blocks, I enabled `SERVEROUTPUT` so that the `DBMS_OUTPUT` results could be displayed.

Each task was executed individually to check that the code compiled and produced output without errors. The outputs shown in the report were obtained from my own testing in SQL Developer.

. E2 and G1 Comparison

E2 uses PL/SQL with a WHILE loop to process the Computer Science employees and calculate the salary statistics.

G1 uses a plain SQL query to calculate the same salary statistics.

After testing both approaches, I compared their results, including the total number of employees, total salary bill, average salary, high earners, low earners, and highest-paid employee.

For this type of salary summary, the plain SQL approach in G1 is more practical because the required results can be obtained directly using aggregate functions and CASE expressions without processing each employee individually in a loop.

.Report

The PDF report contains the SQL code for each task together with screenshots of the corresponding output from Oracle SQL Developer.
