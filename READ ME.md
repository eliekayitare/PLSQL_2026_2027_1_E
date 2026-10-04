INSY 8311 – Database Development with PL/SQL
Assignment 2: PL/SQL Fundamentals

Student Name: Eloge MUGISHA  
Student ID: 27210  
Database: PostgreSQL 17  
Database Tool: pgAdmin 4  

---

1. Introduction

This assignment focuses on the fundamentals of PL/SQL programming, including
variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional statements,
CASE statements, and different types of loops.

The original assignment was designed for an Oracle database environment.
Since I am using PostgreSQL 17 with pgAdmin 4, I adapted the Oracle-specific
PL/SQL syntax to PostgreSQL's PL/pgSQL syntax while maintaining the
programming concepts and techniques required by the assignment.

---

2. Approach Used

I completed the assignment section by section, starting with the SQL recap
and then progressing through the PL/pgSQL tasks.

Section A – SQL Recap

I first completed the two SQL queries required in Section A.

The first query produces a summary for each department, including the number
of employees, total salary bill, average salary, and number of courses.

The second query identifies departments whose total employee salary is
greater than their allocated budget.

I used a LEFT JOIN for the employee information and a correlated subquery
for the number of courses, as required by the assignment.

Section B – Variables and Row Types

In Section B, I practiced declaring variables and retrieving database values.

I used:

- Variables with appropriate data types
- `%TYPE` for variables based on table columns
- `%ROWTYPE` for retrieving a complete employee record
- `SELECT INTO` for assigning database values to variables
- Output statements to display the results

Because PostgreSQL does not use Oracle's `DBMS_OUTPUT.PUT_LINE`, I used
`RAISE NOTICE` to display the output in pgAdmin.

Section C – IF / ELSIF / ELSE

Section C helped me practice conditional logic.

I used IF/ELSIF/ELSE statements for:

- Checking an employee's commission and salary
- Determining course availability
- Classifying a student's age

The conditions were implemented according to the rules given in the
assignment.

Section D – CASE Statements

In Section D, I used CASE statements for different types of classification.

These included:

- Converting an enrollment score into a letter grade
- Assigning department building codes and budget status
- Assigning employee rank based on job title

I also used an IF statement where the assignment required an additional
promotion eligibility check.

Section E – Loops

Section E focused on the three loop types specified in the assignment.

I implemented:

- A basic LOOP for the tuition fee calculator
- A WHILE loop for the Computer Science salary report
- A numeric FOR loop for the academic performance table

For the salary report, I processed the employees in the Computer Science
department and calculated the total salary, average salary, high earners,
low earners, and highest-paid employee.

Section F – Combined Challenge

In Section F, I combined several concepts from the previous sections into
one employee profile report.

The block uses `%ROWTYPE` to retrieve the employee record, calculates years
of service, determines the service status, assigns a pay grade, checks
whether a salary raise is recommended, and uses a FOR loop to analyze the
employee's department.

Section G – SQL Comparison

Finally, I wrote a plain SQL query that produces the same main figures as
the salary report from Section E.

This allowed me to compare a procedural PL/pgSQL approach with a
set-based SQL approach.

---

3. PostgreSQL Adaptation

Since the assignment was originally written for Oracle, some Oracle
constructs had to be adapted for PostgreSQL.

Some of the main adaptations were:

| Oracle 		 | PostgreSQL 	  		   |
|---|---|
| `DBMS_OUTPUT.PUT_LINE` | `RAISE NOTICE` 		   |
| `VARCHAR2` 		 | `VARCHAR`      		   |
| `NUMBER` 		 | `NUMERIC`      		   |
| `SYSDATE` 		 | `CURRENT_DATE`  		   |
| `NVL()` 		 | `COALESCE()`   		   |
| PL/SQL anonymous block | `DO $$ ... $$ LANGUAGE plpgsql` |

The purpose of these changes was to preserve the required logic while
making the code executable in PostgreSQL 17.

---

4. Testing and Verification

I tested the SQL statements and PL/pgSQL blocks in pgAdmin 4 using my
PostgreSQL 17 database.

I executed the different sections and checked the results produced by the
queries and anonymous blocks.

The blocks that produce procedural output displayed their messages in the
pgAdmin Messages section through `RAISE NOTICE`.

I also checked that the queries and blocks executed without errors and
that the output was produced successfully.

Screenshots of the tested outputs are included in the PDF report.

---

5. Lessons Learned

Through this assignment, I learned how procedural database programming
differs from writing ordinary SQL queries.

Some of the main concepts I learned were:

1. How to declare and initialize variables in PL/pgSQL.
2. How `%TYPE` can be used to make variables correspond to table columns.
3. How `%ROWTYPE` can be used to store an entire database row.
4. How `SELECT INTO` retrieves database values into variables.
5. How IF/ELSIF/ELSE statements can be used for decision making.
6. How searched and simple CASE statements can be used for classification.
7. How basic LOOP, WHILE, and FOR loops work in database programming.
8. How SQL and procedural database programming can be combined.
9. How Oracle PL/SQL concepts can be adapted to PostgreSQL PL/pgSQL.

---

6. Challenges Faced

One of the main challenges I faced was that the assignment was originally
written for Oracle, while my database environment is PostgreSQL 17.

Therefore, I had to understand the differences between Oracle PL/SQL and
PostgreSQL PL/pgSQL, especially for output statements, data types, date
functions, and anonymous blocks.

Another challenge was working with loops and making sure that the required
loop type was used for each task instead of replacing it with a different
solution.

I also had to verify the queries against the database to make sure that
they executed correctly and produced the expected type of output.

---

7. Conclusion

This assignment gave me practical experience with PL/pgSQL fundamentals
and helped me understand how procedural logic can be implemented inside a
database.

By completing the assignment in PostgreSQL 17, I practiced variables,
conditions, CASE statements, row types, SELECT INTO, loops, and the
combination of SQL with procedural programming.

Testing the blocks in pgAdmin 4 also helped me understand how to verify
database programs and identify problems during execution.