# Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Vanessa Ishimwe | **ID:** 27968
**Branch:** `27968_vanessa_ishimwe_assignment2`

## What is in this folder

- `27968_vanessa_ishimwe_assignment2.sql`: all the queries and blocks, each with a header and comments
- `27968_vanessa_ishimwe_assignment2.pdf`: the report with every query/block and a screenshot of its output
- `README.md`: this file

## The approach I used

I worked on the `lecturer` user in `XEPDB1`, using the same STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES and DEPARTMENTS tables from the install guide. I did the tasks in the order of the assignment, one block at a time, and I only moved on once a block ran and printed what I expected.

- **Section A (SQL):** For A1(a) I started from DEPARTMENTS and used a LEFT JOIN to EMPLOYEES so that departments without employees still appear. The course count is a correlated subquery. For A1(b) I used GROUP BY with HAVING to keep only departments whose salary bill is higher than the budget.
- **Section B:** I used `%TYPE` for single columns and `%ROWTYPE` for a whole row, and `SELECT INTO` to fill them. For the BOOLEAN in B1, I used an IF to turn it into the text TRUE or FALSE because `DBMS_OUTPUT` cannot print a BOOLEAN.
- **Section C:** I used IF / ELSIF / ELSE. I put the conditions in an order where only one branch can run.
- **Section D:** D1 uses a searched CASE, D2 uses a simple CASE and then a CASE expression, and D3 uses a searched CASE followed by an IF.
- **Section E:** E1 is a basic LOOP with `EXIT WHEN`, E2 is a WHILE loop over an explicit cursor, and E3 is a numeric FOR loop from 1001 to 1010.
- **Section F:** F1 combines everything for employee 5 (Tom Engineer) in one block, following the four steps in the assignment.
- **Section G:** G1 gets the same numbers as E2 with one plain SQL query.

I did not hardcode values I could get from the database, for example the number of Computer Science employees is counted. I only used the IDs that the tasks gave me.

## Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts

Both tables connect to DEPARTMENTS by department name, but they do not connect to each other. If I join both in the same query, every employee row gets repeated for every course of that department (and every course for every employee). So the employee count, the salary total and the course count all get multiplied and become wrong. That is why I counted the courses in a separate correlated subquery.

## How I tested my code

- I ran `SET SERVEROUTPUT ON` before running the blocks, and I ran each block separately.
- After each block, I checked the output against the data in the tables with a normal SELECT, for example `select * from employees where employee_id = 22;`.
- For E2, I compared the totals with the Computer Science row of my A1(a) result, and with the result of my G1 query. [write here whether they matched]
- For E3, I checked a few students by hand (for example 1001 has 4 enrollments, so Full Load).
- For blocks with `SELECT INTO`, I also tried an ID that does not exist to see how the block behaves. [write here what you saw, e.g. ORA-01403 no data found]
- I checked the boundaries of the conditions (for example a score of exactly 90 or 80 in D1, and exactly 25 seats in B2).
- I took the screenshots for the pdf only after every block ran without errors.

## Lessons I learned

- `SELECT INTO` needs exactly one row, otherwise it raises an error (no data found or too many rows).
- `%TYPE` and `%ROWTYPE` are better than guessing data types, because the variable follows the column.
- In a searched CASE, the order of the WHEN lines matters, and the NULL check must come first.
- In a WHILE loop with a cursor, I must fetch again at the end of the loop, otherwise it runs forever.
- Mixing SQL and PL/SQL: a PL/SQL block is only as correct as the SELECT inside it.
- A single SQL query (G1) is shorter than the PL/SQL loop (E2) for the same result.

## Challenges I faced

- Remembering to convert the BOOLEAN to text before printing it.
- Getting the boundaries right in C2 (between 50% and 80%, above 80% but below the maximum, and full).
- Keeping the E2 totals the same as A1(a).
- Formatting the numbers with thousands separators using `TO_CHAR` (I used the `FM` format so there are no extra spaces).
- [add any real problem you met while running the code, and how you solved it]
