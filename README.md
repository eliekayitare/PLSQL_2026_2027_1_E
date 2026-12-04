

Name:  kayitesi costah
Student ID:20251SEN112
Course:  Database Management with PL/SQL
Group:E
Assigment:SQL MESTRY
Date:24/09/2026

This assignment focuses on SQL queries and database operations using the Oracle
database. The tasks cover filtering, sorting, aggregate functions, joins,
Sub queries, table modification, data modification, views, and ranking.
 Database Used
The assignment was performed using the XEPDB1 database schema.
The database was checked before working on the queries. The observed records
were:
Students 48
Courses  15
Enrollments  29
Employees  40
Departments  6


Section A -filtering,sorting and expressions
I used SELECT, WHERE, ORDER BY, CASE, LIKE and date conditions to retrieve
and classify the required student and course information.
A1
 returned 22 students who met the required GPA condition.
A2
 returned 5 courses matching the required Computer Science department and
four-credit condition.

Section B – Aggregate and grouping
I used aggregate functions such as COUNT, AVG, MAX and MIN together with
GROUP BY and HAVING to summarize employee, course and student information.

Section C – Joins
I used INNER JOIN, LEFT JOIN and SELF JOIN to combine information from related
tables and to identify records with and without matching records.

Section D – Subqueries
I used normal, correlated and IN sub queries to retrieve information based on
results from other queries.

Section E – Data definition and Modification
I used ALTER TABLE to add a foreign key, UPDATE to modify Engineering
employee salaries, DELETE to remove records matching the specified conditions,
and CREATE VIEW to create the honor roll view.
For E3, the matching records were selected first before the DELETE operation.

 Section F – Ranking
I used the RANK analytic function to rank students according to GPA within
their enrollment-date cohort.

