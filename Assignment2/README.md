# PL/SQL Assignment 2

Student: Umwali Keza Kenia
Student ID:29079
Course: PL/SQL
Assignment: Assignment 2

## 1. Introduction

This assignment focuses on SQL and PL/SQL programming using the Oracle database. It uses the database schema from the previous assignment and covers SQL queries, variables, `%TYPE`, `%ROWTYPE`, conditional statements, loops, cursors, CASE expressions, and formatted output using `DBMS_OUTPUT.PUT_LINE`.

I completed the assignment using Oracle SQL Developer and the XEPDB1 database.

## 2. Approach Used

I worked through the assignment from Section A to Section G and tested the queries and PL/SQL blocks in Oracle SQL Developer.

In Section A, I used SQL statements to retrieve and summarize information from the database. I used joins and aggregate functions such as `COUNT`, `SUM`, and `AVG`, as well as `GROUP BY` and `HAVING`. For the department summary, I also used a correlated subquery to count courses for each department without incorrectly multiplying the employee results.

In Sections B to D, I practiced using PL/SQL variables, `%TYPE`, `%ROWTYPE`, `IF/ELSIF/ELSE`, and `CASE`. I used `SELECT INTO` statements to retrieve information from the database and displayed the results using `DBMS_OUTPUT.PUT_LINE`.

In Section E, I practiced different types of loops. I used a basic `LOOP` for the tuition calculation, a `WHILE LOOP` with an explicit cursor for the Computer Science salary report, and a numeric `FOR LOOP` to process the student IDs from 1001 to 1010.

In Section F, I combined several PL/SQL concepts in one block for the employee report. I used `%ROWTYPE`, service-year calculation, conditional logic, a CASE expression, a salary calculation, and a FOR loop for the department summary.

In Section G, I wrote a plain SQL query to produce the same main salary-report figures as E2. I compared the results from E2 and G1 to verify that the two approaches produced the same figures.

## 3. Testing and Verification

I tested the queries and PL/SQL blocks in Oracle SQL Developer as I completed each task. I enabled server output so that I could see the results of the PL/SQL blocks.

```sql
SET SERVEROUTPUT ON
```

After running each block, I checked the displayed output against the requirements of the task before continuing.

For example, in E2, the PL/SQL salary report for the Computer Science department returned 16 employees, a total salary bill of RWF 1,147,000, an average salary of RWF 71,687.50, 5 high earners, 4 low earners, and a highest salary of RWF 102,000.

I then compared these figures with the Computer Science results from the Section A department summary. The figures matched.

For E3, I tested the FOR loop using student IDs from 1001 to 1010. The block printed all 10 students and produced the performance summary based on their GPA and course load.

For F1, I tested the employee report using employee ID 5. The output displayed the employee information, years of service, service status, pay grade, proposed salary, and department summary.

For G1, my first SQL query produced an `ORA-00937` error. I reviewed the query, corrected the aggregate section, and ran it again. The corrected query returned the same main salary figures as E2, which allowed me to verify the results.

The screenshots included in the PDF were taken from the outputs produced while testing the queries and PL/SQL blocks.

## 4. Lessons Learned

This assignment helped me understand how SQL and PL/SQL can be used together to work with data in an Oracle database.

I learned how `%TYPE` can be used to declare a variable based on a database column and how `%ROWTYPE` can hold an entire row from a table.

I also improved my understanding of `IF`, `ELSIF`, and `CASE` statements and learned how to use them to make decisions based on database values.

Working with the different loops helped me understand when to use a basic `LOOP`, `WHILE LOOP`, and `FOR LOOP`. I also learned how an explicit cursor can be opened, fetched from, checked using `%NOTFOUND`, and closed.

Another lesson was understanding how joins and aggregate functions can affect results. In Section A, I learned why directly joining employees and courses can cause counts to be multiplied and why a correlated subquery can be used to avoid this problem.

## 5. Challenges Faced

One challenge I faced was understanding how to work with explicit cursors and loops. I needed to understand the order of opening the cursor, fetching rows, checking `%NOTFOUND`, processing the data, and closing the cursor.

I also had a problem in Section G when my first SQL query produced an `ORA-00937` error. The problem was related to combining aggregate functions with the other expression in the query. I corrected the query and tested it again until it produced the required result.

Another challenge was making sure that the PL/SQL results matched the SQL results. I solved this by comparing the output of E2 with the department summary from Section A and then comparing E2 with the plain SQL query in G1.

## 6. Conclusion

This assignment gave me practical experience with both SQL and PL/SQL in Oracle. I practiced variables, `%TYPE`, `%ROWTYPE`, conditions, CASE expressions, loops, explicit cursors, and `DBMS_OUTPUT.PUT_LINE`.

The testing process also helped me understand the importance of checking database output rather than only checking whether the code runs successfully. Comparing the results between different sections helped me verify that my calculations and queries were producing consistent results.
