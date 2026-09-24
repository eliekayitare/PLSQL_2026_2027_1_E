Assignment 1: SQL

Description

This repository contains my SQL solutions for Assignment 1. The queries are written to run in Oracle Database using SQL Developer.

Requirements we use before running the queries are:

.Oracle Database / Oracle XE installed
.Oracle SQL Developer installed
.Access to the XEPDB1 database
.run sql command line 
.A user with permission to create and query the required tables
.Database Schema

The assignment we use the following tables:

.STUDENTS
.COURSES
.ENROLLMENTS
.EMPLOYEES
.DEPARTMENTS

How we Run the SQL Queries

Step 1: Open Oracle SQL Developer

Open Oracle SQL Developer.

Step 2: Connect to the Database

Create or select your connection and make sure the connection is pointing to lecture database. 
Step 3: Create and retrieve the Tables

If the tables don't exist, run the database setup SQL file first.

Open the setup SQL file and execute it using Run Script F5.

The setup should show or create the required tables:

.STUDENTS
.COURSES
.ENROLLMENTS
.EMPLOYEES
.DEPARTMENTS

Step 4: Insert the Data
as a sample given in pdf before. 

Use Run Script (F5) in SQL Developer to see output.

Step 5: Assignment Queries

Open the SQL file containing the assignment solutions.

Run each query complete with script using F5 - Run Script

The queries are organized according to the assignment sections.

Step 6: To check Results

After executing a query, check the results in the Script Output.

Make sure the results match the requirements given in the assignment.

Example:

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

Script output display:

ENROLLMENT_ID STUDENT_ID  COURSE_ID ENROLLMEN GR      SCORE STATUS              
------------- ---------- ---------- --------- -- ---------- --------------------
            8       1004        103 04-SEP-24 C          72 Active              
           20       1010        102 07-SEP-24 C          70 Active              
           26       1016        106 10-SEP-24 C        71.5 Active              
           50       1040        101 22-SEP-24 C        72.5 Active              
           70       1010        114 02-OCT-24 C          71 Active              


5 rows deleted. 

NOTE: 	.sometimes error can occur, try to check and understand what indicated after execut output. 
	.Run the database setup before running the assignment queries to avoid errors and crush.
	.Make sure you are connected to the exact database.
	.Do not modify the table names or column names unless required.
file we were assigned to create:
 	.README.md
	.report.pdf
	.query.sql 