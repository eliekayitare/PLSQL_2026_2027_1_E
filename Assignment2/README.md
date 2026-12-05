# INSY 8311 - Assignment 2: PL/SQL Fundamentals

**Student:** Jarwin Worquie Monboe | **ID:** 26233
**Schema:** LECTURER | **Database:** XEPDB1 (run in Oracle SQL Developer)

## Overview
This assignment applies SQL and PL/SQL concepts to the university database. The work is organized from A1 to G1 and uses SQL queries, anonymous PL/SQL blocks, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional statements, `CASE`, and the three loop forms.

## Approach
- **A1:** Used a `LEFT JOIN` to keep all departments in the report and a correlated subquery to count each department's courses. The second query uses `GROUP BY` and `HAVING` to show departments whose salary bill is above budget.
- **B:** Declared variables, printed values with `DBMS_OUTPUT`, fetched column values with `%TYPE`, and fetched a full employee record with `%ROWTYPE`.
- **C:** Used `IF / ELSIF / ELSE` to classify commission, course availability, and student age.
- **D:** Used searched and simple `CASE` logic for grade conversion, department building codes, budget status, and job-title ranking.
- **E:** Used a basic `LOOP` for tuition totals, a cursor-driven `WHILE` loop for the Computer Science salary report, and a numeric `FOR` loop for student performance.
- **F:** Combined row fetching, service classification, salary grading, and a department `FOR` loop in one employee report.
- **G:** Used a plain SQL aggregate query to independently check the E2 salary report.

## Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts (A1)
Joining both tables to DEPARTMENTS in the same grouped query multiplies rows: every employee in a department is paired with every course in that department. For Computer Science (16 employees, 10 courses) the join would return 16 x 10 = 160 rows, so `COUNT` of employees or courses, and `SUM(salary)`, would be inflated. I avoided this by using a `LEFT JOIN` for employees only and a separate correlated subquery for the course count.

## Results and verification
The script returned six department rows in A1(a). Computer Science had 16 employees, a total salary bill of RWF 1,161,000, an average salary of RWF 72,562.50, and 10 courses. A1(b) identified Computer Science as over budget by RWF 411,000.

The E2 and G1 checks agreed on the Computer Science figures, and both match the Computer Science row of A1(a):

| Measure | E2 (WHILE loop) | G1 (SQL query) |
|---|---|---|
| Employees | 16 | 16 |
| Total salary bill | RWF 1,161,000 | RWF 1,161,000 |
| Average salary | RWF 72,562.50 | RWF 72,562.50 |
| High earners (above RWF 75,000) | 5 | 5 |
| Low earners (below RWF 65,000) | 3 | 3 |
| Highest-paid employee | Amy Professor | Amy Professor |
| Highest salary | RWF 102,000 | RWF 102,000 |

For a one-time summary I would normally choose the plain SQL query, because the database calculates aggregates directly and the query is shorter. The PL/SQL `WHILE` loop is useful here because the assignment tests procedural iteration and allows extra processing while each row is fetched.

## Lessons learned
I learned how `%TYPE` and `%ROWTYPE` make it easier to work with existing table columns and complete records. In F1, `%ROWTYPE` let me fetch Tom's employee record into one variable instead of declaring a separate variable for every column. Comparing E2 with G1 also helped me notice that matching totals was not enough: both methods needed the same rule for choosing the highest-paid employee when salaries are tied.

## Challenges and notes
- **Getting the output to match the assignment.** This took more time than I expected. Some early blocks printed messages such as `Status: Low enrollment` and `Grade Check: MATCH`, but the brief asked for different wording and layouts. I had to go back through blocks C1-C3, D1, D3, E1, E2 and F1, adjust the output, and run them again. E3 was also frustrating because I got `ORA-01481: invalid number format model` while formatting the GPA. I fixed that by using `TO_CHAR(v_gpa, 'TM9')` and `RPAD` to line up the output columns.
- **Keeping E2 and G1 consistent.** E2 orders employees by `employee_id` and only replaces the current highest-paid employee when a strictly higher salary is found. G1 therefore uses `employee_id ASC` as a secondary ordering in `KEEP (DENSE_RANK FIRST ...)` so a salary tie is resolved the same way.
- **Dates.** The age and years-of-service calculations in B3, C3, and F1 use `SYSDATE`. Their displayed values can change when the script is run on a later date, so the screenshots record the values returned during this testing session.
- **Environment.** The script was run with `SET SERVEROUTPUT ON` in SQL Developer against the LECTURER schema in XEPDB1. The outputs in the report are the results observed during that run.
