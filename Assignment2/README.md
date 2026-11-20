# INSY 8311 – Assignment 2: PL/SQL Fundamentals

**Student:** Obay Eljinaid Benoof Abbas | **ID:** 28801
**Branch:** `28801_obay_abbas_assignment2`

## What is in this folder

| File | What it is |
|---|---|
| `28801_obay_abbas_assignment2.sql` | All my queries and PL/SQL blocks (Tasks A1 to G1), with a header and comments on each one |
| `28801_obay_abbas_assignment2.pdf` | My report: every query and block, with a screenshot of its output |
| `README.md` | This file |

## A1: Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts

When I join both tables to DEPARTMENTS in the same query, every employee gets repeated once for each course in that department, and every course gets repeated once for each employee. The rows multiply, so COUNT and SUM give numbers that are too big. For example, Computer Science has 10 courses, so its salary bill would be counted 10 times. To avoid this, I joined only EMPLOYEES with a LEFT JOIN and counted the courses in a separate correlated subquery.

## My approach

- **Setup:** I started with `SET SERVEROUTPUT ON;`. Then I ran `DESC` on the five tables so I would use the correct column names.
- **Section A (SQL recap):** I used a LEFT JOIN so departments without employees still show up (English shows 0). A correlated subquery counts the courses. For A1(b) I used GROUP BY with HAVING, and only Computer Science is over its budget.
- **Section B (variables):** I used `%TYPE` and `%ROWTYPE` whenever a variable holds a column value. DBMS_OUTPUT cannot print a BOOLEAN, so I turned it into text with a CASE.
- **Section C (IF / ELSIF / ELSE):** I wrote the conditions so that only one message is printed. I used `NVL` for a NULL commission, and I put the cohort note in its own IF, as the task asks.
- **Section D (CASE):** I used a searched CASE for ranges (grades, job titles, budget status) and a simple CASE for exact matches (building codes). In D1 I check for NULL first, so a score that is not graded yet is not shown as an F.
- **Section E (loops):** E1 uses a basic LOOP with `EXIT WHEN`. E2 uses a cursor with a WHILE loop and `%FOUND`. E3 uses a FOR loop over student IDs 1001 to 1010, with two CASE expressions and a counter for each label.
- **Section F (combined challenge):** One block with four steps. I chose the pay grades myself (1 to 5) and wrote the salary ranges in a comment at the top. A FOR loop goes through Tom's department to count his colleagues, find the highest salary, and count how many people earn more than him.
- **Section G (plain SQL):** One query gives the same numbers as E2. It uses `COUNT(CASE ...)` for the high and low earners and `KEEP (DENSE_RANK FIRST ...)` for the highest-paid employee.
- **Checking my results:** The Computer Science numbers from A1(a) (16 employees, RWF 1,129,000 in total, average 70,562.5) are the same in E2 and G1. In real work I would use the plain SQL version (G1), because it is shorter and the database does the work in one step.

## What I learned

- `%TYPE` and `%ROWTYPE` make the code safer, because the variables follow the table if a column type changes.
- A BOOLEAN can be used in conditions, but it cannot be printed directly. I have to convert it first.
- The order of conditions matters. In IF/ELSIF and in a searched CASE, the first true branch wins, so I have to be careful with NULL checks and boundary values like `<= 0.8` and `< max_students`.
- If one value in a calculation is NULL, the result is NULL. That is why I needed `NVL` in C1.
- If I join two one-to-many tables to the same parent table, the rows multiply. Each one should be counted separately.
- The same result can come from a PL/SQL loop (E2) or from one SQL query (G1). SQL is simpler and faster, and PL/SQL is better when I really need step-by-step logic.
- Getting the same numbers from two different methods is a good way to check that my code is right.

## Challenges I faced

- **The Run button was missing in SQL Developer.** My script was open as a plain file with no database connection, so the run buttons did not show. I fixed it by changing the connection of the file. After that, I used F5 (Run Script) for the PL/SQL blocks so the output shows in Script Output, and Ctrl+Enter for the plain SELECT queries.
- **Column names.** I did not want to guess them, so I ran `DESC` on all five tables first. This matters because a block that does not compile gets 0.
- **E1 stopped at 17 credits, not 15.** I add whole courses, and the loop stops only when the total is 15 or more. So it went from 14 to 17. This is what the task describes.
- **Keeping the numbers consistent.** E2 and G1 had to match the Computer Science row from A1(a), so I compared them after running each one.
- **Git.** I worked only on my own branch, made small commits, and did not push to `main`.
