# Assignment 2 – PL/SQL Fundamentals

1. Introduction

This assignment focused on the basic concepts of PL/SQL, including variables, conditions, CASE statements, loops, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, and `DBMS_OUTPUT`.

The work was completed using the database schema provided for the course, which contains the STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS tables.

2. Steps Followed

 Step 1: Prepared the Database Environment

I used the existing database setup from the previous assignment and connected to the `XEPDB1` database using the lecturer's schema.

Before testing the PL/SQL blocks, I enabled output using:

```sql
SET SERVEROUTPUT ON;
```

This allowed me to see the results produced by `DBMS_OUTPUT.PUT_LINE`.

 Step 2: Completed the SQL Recap

I first completed Section A using normal SQL.

For A1(a), I used the DEPARTMENTS table together with EMPLOYEES and a correlated subquery for the number of courses.

For A1(b), I used `GROUP BY` and `HAVING` to find departments whose total salary was higher than their budget.

I checked the results before moving to the PL/SQL sections.

 Step 3: Worked on Variables and Records

For Section B, I created anonymous PL/SQL blocks.

I practiced declaring variables, assigning values, printing them with `DBMS_OUTPUT.PUT_LINE`, and using `%TYPE`.

I also used `SELECT INTO` to retrieve data from the database.

For B3, I used `%ROWTYPE` to retrieve a complete employee record.

 Step 4: Worked on Conditions

In Section C, I used `IF`, `ELSIF`, and `ELSE` statements.

I retrieved the required information from the database and then used conditions to classify employees, course availability, and student age.

I ran each block separately and checked the output for errors.

 Step 5: Worked on CASE Statements

For Section D, I practiced both searched CASE statements and simple CASE statements.

I used CASE to convert scores into grades, assign department building codes, determine budget status, and classify employee job titles.

 Step 6: Worked on Loops

For Section E, I practiced the three loop types required by the assignment:

* Basic `LOOP`
* `WHILE` loop
* Numeric `FOR` loop

I used the loops to calculate tuition, prepare the Computer Science salary report, and display student academic performance.

 Step 7: Completed the Combined Challenge

For Section F, I combined the concepts learned in the previous sections.

I used `%ROWTYPE`, conditions, CASE, calculations, and a FOR loop to create the employee profile report for employee 5.

Step 8: Completed the Final SQL Comparison

For Section G, I wrote a normal SQL query that produces the same main salary statistics as the E2 PL/SQL report.

I compared the SQL result with the PL/SQL result to make sure the calculations were consistent.

Step 9: Tested the Work

I ran the queries and PL/SQL blocks against my database and checked the output.

When errors occurred, I checked the SQL/PLSQL syntax, variable declarations, table and column names, and the conditions used in the blocks.

I also compared the results between related tasks, especially A1(a), E2, and G1.

Step 10: Prepared the Report

After testing the blocks, I collected the outputs and screenshots.

I organized the PDF report according to Sections A to G and included the code, output screenshots, and a short comment explaining each task.

---

 3. Challenges Faced

One challenge I faced was understanding the difference between normal SQL and PL/SQL. SQL is mainly used to retrieve and manipulate data, while PL/SQL allowed me to add variables, conditions, loops, and other programming logic.

Another challenge was using `SELECT INTO` correctly because the query has to return the expected result into the declared variables.

I also found `%TYPE` and `%ROWTYPE` confusing at first, especially understanding when to use a variable based on one column and when to store an entire row.

Working with loops was another challenge because I had to make sure the loop condition was correct and that the loop eventually stopped.

I also had to pay attention to the required technique in each question because some questions specifically required a particular type of loop, CASE statement, or variable declaration.


 4. Lessons Learned

Through this assignment, I learned how PL/SQL can combine SQL with programming concepts.

I learned how to:

* Declare and initialize PL/SQL variables.
* Use `%TYPE` and `%ROWTYPE`.
* Retrieve database values using `SELECT INTO`.
* Display results using `DBMS_OUTPUT.PUT_LINE`.
* Use `IF`, `ELSIF`, and `ELSE`.
* Use simple and searched `CASE`.
* Use basic, WHILE, and FOR loops.
* Perform calculations inside PL/SQL blocks.
* Compare SQL and PL/SQL approaches.
* Test and debug PL/SQL blocks.

I also learned that SQL knowledge is still important when working with PL/SQL because PL/SQL blocks often contain SQL statements.

 5. What I Would Improve With More Time

If I had more time, I would test every block more carefully with different possible values and conditions instead of only checking the required records.

I would also spend more time improving the formatting of the output so that the reports are easier to read.

I would review the different types of loops and CASE statements again to become more confident with choosing the correct one for each problem.

I would also test the code from a clean database session and verify every result against an independent SQL query where possible.

Finally, I would spend more time reviewing the whole assignment before submission so that I could identify and correct any small errors earlier.

 6. Conclusion

This assignment helped me understand the basic structure and use of PL/SQL. I was able to practice variables, records, conditions, CASE statements, loops, and database queries in anonymous PL/SQL blocks.

The assignment also helped me understand how SQL and PL/SQL can be used together to solve database problems.
