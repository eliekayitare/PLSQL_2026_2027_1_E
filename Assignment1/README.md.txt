1.OVERVIEW
This repository contains the SQL scripts, testing documentation, and verification results(Screenshots of the queries that run correctly) for Assignment 1. The assignment involved setting up an Oracle Database environment, configuring the sample relational schema (comprising Students, Courses, Enrollments, Employees, and Departments), and executing relational queries across filtering, aggregation, table joins, subqueries, and DDL/DML operations.

2.ENVIRONMENT SETUP
Database / Client: Oracle Database / Oracle SQL Developer.Schema Initialization: Executed the provided setup/configuration script to initialize tables and populate sample records:
-STUDENTS 
-COURSES 
-ENROLLMENTS
-EMPLOYEES 
-DEPARTMENTS 

3.CHALLENGES FACED
Setting up and configuring the local Oracle Database environment presented a few initial hurdles. Establishing a reliable connection between Oracle SQL Developer and the local database instance was challenging due to persistent connection failures and ORA-12541 TNS listener errors during initial startup. Additionally, managing the execution scope of the database setup scripts required careful attention, as running multi-statement initialization scripts repeatedly often resulted in duplicate object errors when schema tables or constraints already existed.


Challenge 1: Foreign Key Schema Mismatches (ORA-00904: invalid identifier)
In Section B question 1 (calculating average employee salary per department), attempting an explicit join between EMPLOYEES and DEPARTMENTS using ON e.department_id = d.department_id caused an invalid identifier error.

After Reviewing the schema structure revealed that EMPLOYEES does not use a surrogate integer key for departments; instead, it references departments directly by name (employees.department $\rightarrow$ departments.department_name). The join condition was updated to match on the string attribute.

Challenge 2: DDL Inline Foreign Key SyntaxContext: In Section E question 1 we were asked to  (adding the advisor_id column to STUDENTS), running ALTER TABLE students ADD advisor_id NUMBER CONSTRAINT fk_advisor FOREIGN KEY (advisor_id) REFERENCES employees(employee_id); threw a syntax error.
In Oracle SQL's ALTER TABLE ADD clause, inline column-level definitions do not accept the redundant FOREIGN KEY (...) clause keywords. The statement was revised to use the standard inline reference syntax (ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES employees(employee_id)).

Challenge 3: : DDL Transaction Persistence; Re-executing corrected DDL scripts after a partial constraint failure triggered ORA-01430.
Unlike DML statements, DDL commands in Oracle trigger an implicit COMMIT. Because the column addition succeeded before the constraint validation failed, the column remained in the schema. A cleanup statement (ALTER TABLE students DROP COLUMN advisor_id;) was executed prior to testing the final combined DDL command.