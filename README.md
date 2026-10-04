Database with PL/SQL Assignment:

Name: Nelia Pius Okumu
ID: 28215

About the Assignment

This repository contains my Oracle SQL and PL/SQL assignment. I used the tables and data from my Oracle database and wrote SQL queries and PL/SQL blocks to answer the assignment questions.

The assignment helped me practice both normal SQL and procedural programming using PL/SQL.

What I Used
Oracle Database
SQL Developer
SQL
PL/SQL
DBMS_OUTPUT

My Approach

I completed the assignment in different sections, starting with basic SQL and then moving to PL/SQL concepts.

A1 - Plain SQL

I started with normal SQL queries.

A1(a): I created a department overview showing the number of employees, total salary, average salary, and number of courses for each department.

A1(b): I checked which departments had a total salary bill greater than their budget.

B - Variables and Data Retrieval

In this section, I practiced:

Declaring PL/SQL variables
Using DBMS_OUTPUT
Using SELECT INTO
Using %TYPE
Using %ROWTYPE

C - IF Statements

I used IF, ELSIF, and ELSE statements to make decisions based on employee, course, and student data.

D - CASE Statements

I practiced different types of CASE statements and expressions, including:

Searched CASE
Simple CASE
CASE expressions

I used them for grading, department building codes, budget status, and employee ranking.

E - Loops

I practiced three types of loops:

Basic LOOP
WHILE loop
Numeric FOR loop

I used them for calculations, salary reporting, and academic performance reporting.

F - Combined PL/SQL

In F1, I combined several PL/SQL concepts into one employee profile report. I used %ROWTYPE, calculations, IF statements, CASE, and a FOR loop.

G - Plain SQL Check

In G1, I used a normal SQL query to calculate the Computer Science salary statistics again. This allowed me to compare the results with the results I obtained in E2.

Main Results

Some of the main results from my execution were:

Computer Science has 16 employees.
The Computer Science total salary bill is RWF 1,147,000.
The Computer Science average salary is RWF 71,687.50.
Amy Professor is the highest-paid Computer Science employee at RWF 102,000.
Computer Science is RWF 397,000 over budget.
The tuition loop finished at 17 credits and RWF 2,550,000.
The E3 loop processed 10 students.
Tom Engineer's report recommended a salary increase to RWF 88,000.

What I Learned

From this assignment, I learned:

How to use joins and aggregate functions.
How GROUP BY and HAVING work.
How to retrieve values into PL/SQL variables.
The difference between %TYPE and %ROWTYPE.
How to use IF and CASE statements for decision-making.
How different PL/SQL loops work.
How an explicit cursor can be used to process database records.
How PL/SQL results can be checked using a normal SQL query.
Challenges I Handled

While writing the assignment, I faced a few technical challenges and learned how to handle them:

In A1(a), I used a correlated subquery so that the number of courses would not be incorrectly multiplied by the employee rows.
In B1, I had to convert the BOOLEAN value to text before displaying it using DBMS_OUTPUT.
In C1, I used NVL to handle a possible NULL commission value.
In E1, I used an exit condition so that the loop would stop when the required number of credits was reached.
In E2, I used %FOUND with a cursor and WHILE loop to control the processing of employee records.
In F1, I had to combine several PL/SQL concepts in one report, which required me to make sure the different parts of the block worked together correctly.

Conclusion
This assignment gave me practical experience with Oracle SQL and PL/SQL. I practiced retrieving, filtering, and analyzing database data, and I also learned how to use procedural features such as variables, conditions, CASE statements, loops, and cursors.
I also learned how to compare results obtained from PL/SQL with results from a normal SQL query. Overall, the assignment helped me understand how SQL and PL/SQL can be used together to solve database problems.
