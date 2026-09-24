# SQL Assignment 1

## Student Information

* Student ID: 29079
* Name: Umwali Keza Kenia
* Database: Oracle Database
* Pluggable Database: XEPDB1

## Assignment Description

This assignment demonstrates the use of core SQL concepts using the existing Oracle database schema. The tasks cover filtering, sorting, expressions, aggregation, grouping, joins, subqueries, data definition, data manipulation, and a window function.

The main tables used in this assignment are:

* STUDENTS
* COURSES
* ENROLLMENTS
* EMPLOYEES
* DEPARTMENTS

## Requirements

Before running the SQL file, make sure that:

1. Oracle Database is running.
2. The `XEPDB1` pluggable database is available.
3. The lecturer user has access to the required tables.
4. Oracle SQL Developer is installed and available.
5. The database contains the required tables and data.

## Database Connection

To run the assignment using Oracle SQL Developer:

1. Open Oracle SQL Developer.
2. Select the lecturer connection.
3. Connect to the `XEPDB1` database.
4. After the connection is successful, open a SQL Worksheet.

## How to Run the SQL Queries

The queries should be run one at a time.

1. Open the SQL file in Oracle SQL Developer.
2. Make sure the SQL Worksheet is connected to the lecturer user in `XEPDB1`.
3. Select one SQL query at a time.
4. Click the Run Statement button (the green play button).
5. Check the output displayed in the results section.
6. Compare the output with the requirement of the corresponding question.
7. Continue with the next query.

Each query in the SQL file is preceded by comments explaining the purpose of the code and the SQL concepts being used.

## Order of the Assignment

The SQL file is organized according to the assignment sections:

* Section A:A1–A4
* Section B:B1–B5
* Section C:C1–C5
* Section D:D1–D4
* Section E:E1–E4
* Section F:F1

The queries should be tested in this order.

## Important Notes for Section E

Some statements in Section E modify the database, so they should be executed carefully.

### E1 – Adding the Advisor Column

E1 adds an `advisor_id` column to the `STUDENTS` table and creates a foreign key referencing `EMPLOYEES(employee_id)`.

This changes the structure of the `STUDENTS` table. Therefore, E1 should not be executed repeatedly on the same database because the column and constraint may already exist.

### E2 – Updating Salaries

E2 increases the salary of every employee in the Engineering department by 5%.

This is an `UPDATE` statement and changes the existing salary values in the database.

### E3 – Deleting Enrollments

E3 contains two statements.

First, the `SELECT` statement is executed to identify the records that satisfy the deletion conditions:

* Status is `Active`
* Grade is `C`
* Score is below `73`

After checking the records, the `DELETE` statement can be executed.

### E4 – Creating the View

E4 creates a view named `honor_roll`. After creating the view, the `SELECT * FROM honor_roll` query can be run to verify that the view was created correctly.

The `CREATE VIEW` statement should not be executed repeatedly if the view already exists.


## Files Included

The `Assignment1` folder contains:

* The SQL file containing all assignment queries and comments.
* The PDF report containing the approach used for each question, what was learned, challenges encountered, and possible improvements.
* This `README.md` file containing the steps for running the SQL queries.         
