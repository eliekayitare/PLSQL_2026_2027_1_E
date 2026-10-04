# INSY 8311 - Database Development with PL/SQL
## Assignment 2: PL/SQL Fundamentals

**Student Name:** NIYONKURU Patrick  
**Student ID:** 20251SEN018  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Assignment:** Assignment 2 - PL/SQL 

---



## 1. Approach Used

I used the following approach to complete the assignment:

###  Understanding the  Database i will use

First, I reviewed the tables to check whether they contain true informations needed because we had modified the tables in assignment1 so i entered the true information in tables.

The main tables i used are:

- STUDENTS for student information.
- COURSES for course information.
- ENROLLMENTS for students enrolled in courses.
- EMPLOYEES for employee information.
- DEPARTMENTS for department information.

Understanding the tables helped me know which table and column should be used for each question.

###1.1 Writing the SQL Queries

For Section A, I used normal SQL queries to retrieve and summarize information from the database.

I used:

- LEFT JOIN to make sure departments with no employees or courses could still appear.
- GROUP BY to summarize department information.
- HAVING to filter departments based on their total salary.
- Correlated subqueries where required to calculate course counts.

### 1.2 Writing PL/SQL Block

For Sections B to F, i created  PL/SQL blocks.

Each block contains:

. A comment explaining the question.
. Variable declarations.
. SQL statements or PL/SQL logic.
. Conditions or loops where required.
. `DBMS_OUTPUT.PUT_LINE` statements to display the results.

I also used `SET SERVEROUTPUT ON` so that the output from the PL/SQL blocks could be displayed.

###1.3  Using Variables and Data Types

I used different PL/SQL variable types depending on the requirements of each question.

For example:

- VARCHAR2 for text values.
- NUMBER for numerical values.
- DATE for dates.
- BOOLEAN for true/false conditions.
- %TYPE to make variables use the same data type as database columns.
- %ROWTYPE when I needed to retrieve an entire row from a table.

### 1.4 Using Conditions

I practiced different ways of making decisions in PL/SQL.

These included:

- IF
- IF...ELSIF...ELSE
- Simple CASE
- Searched CASE
- CASE expressions

These conditions were used for things such as checking salaries, course availability, student age, grades, and promotion eligibility.

### 1.5 Using Loops

I used the different loop structures required by the assignment:

- Basic LOOP
- WHILE LOOP
- Numeric FOR LOOP

The loops were used for tasks such as calculating tuition, processing employees, and displaying student information.

### 1.6 Testing the Blocks

After writing each block, I executed it and checked the output.

When an error occurred, I reviewed the code and corrected the problem before running it again.

---

### 1.7 . Why joining EMPLOYEES and COURSES TO DEPARTMENT in the same query gives wrong counts:

joining both tables causes row multiplication when a department has many employees and many courses.
this makes employees counts,course counts ,and salary total appear higher than they are so the 
course count should be calculated separately using corrrlated subquery


## 2. Lessons Learned

This assignment helped me understand several important PL/SQL concepts.

###2.1  Difference Between SQL and PL/SQL

I learned that SQL is mainly used to retrieve and manipulate data, while PL/SQL allows SQL statements to be combined with programming concepts such as variables, conditions, and loops.

### 2.2 Variables

I learned how to declare and use variables in PL/SQL.



### 2.3 %TYPE

I learned that %TYPE can be used to declare a variable using the same data type as a column in a database table.


### 2.4 %ROWTYPE

I learned that %ROWTYPE can be used when I want to store an entire row returned from a table.

This was useful when retrieving complete employee records.

###  SELECT INTO

I learned how SELECT INTO can retrieve database values and store them inside PL/SQL variables.

###2.5  Conditions

I learned how IF, ELSIF, ELSE, and CASE statements allow a PL/SQL program to make decisions based on data.

### 2.6 Loops

I learned that loops are useful when the same operation needs to be repeated.

Loop i used are:

- Basic LOOP
- WHILE LOOP
- FOR LOOP



---
## 3 Challenges Faced

### 3.1 I faced synthax errors where by there are lines that i wrote the spellings of some words wrongly or writing table names wrongly and forgeting commas and under scores.
Solution: i solved by analysing my scripts well to identify those errors



  
### 3.2 Formatting Output

Formatting numerical results was another challenge.

 when i was displaying large tuition values using TO_CHAR, i got such results #######.
I learned that number formatting must provide enough space for the expected value.


### 3.3 Managing explicit cursor was not easy because it required being patient because it failed for me many times




