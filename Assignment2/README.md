# INSY 8311 – Assignment 2: PL/SQL Fundamentals

**Student:** Kavumbagu Nicolas | **ID:** 28289
**Schema:** LECTURER on XEPDB1 | **Tool:** Oracle SQL Developer

## What is in this folder

- `28289_nicolas_kavumbagu_assignment2.sql` – all 16 tasks (A1a to G1), each with the required comment header
- `28289_nicolas_kavumbagu_assignment2.pdf` – every query and block with a screenshot of its output
- `README.md` – this file

## Approach

I worked one task at a time. For each task I wrote the block, selected it from `DECLARE` down to the `/` line, and ran it with F5 so the result appeared in the Script Output tab. I ran `SET SERVEROUTPUT ON` first, because without it `DBMS_OUTPUT.PUT_LINE` prints nothing.

- **Section A (SQL):** a LEFT JOIN keeps departments with no employees, and the course count is a correlated subquery so it is not multiplied by the employee join. NVL turns the NULL totals of empty departments into 0. A1(b) uses GROUP BY with HAVING because a WHERE clause cannot filter on SUM.
- **Sections B to D:** variables use `%TYPE` and `%ROWTYPE` instead of guessed data types. Each fetch uses `SELECT INTO` with a `NO_DATA_FOUND` handler. C uses IF/ELSIF/ELSE, D uses a simple CASE, a searched CASE and a CASE expression.
- **Section E:** E1 is a basic LOOP with `EXIT WHEN`, E2 is a WHILE loop over an explicit cursor, E3 is a numeric FOR loop.
- **Section F:** one block that combines the profile, the pay grade, the department loop and the formatted report.
- **Section G:** one aggregate SQL query with `KEEP (DENSE_RANK FIRST ...)` to get the highest-paid name.

### Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts

If both tables are joined to DEPARTMENTS in the same query, every employee row is paired with every course row of the same department. A department with 16 employees and 10 courses becomes 160 rows, so `COUNT` and `SUM` are multiplied by the other table. That is why the course count is a separate correlated subquery.

## How I tested

- I checked E2 against the Computer Science row of A1(a): 16 employees, a salary bill of 1,147,000 and an average of 71,687.50 in both.
- I checked G1 against E2: total employees, salary bill, average, high earners (5), low earners (4) and the highest paid (Amy Professor, 102,000) are the same.
- I ran every block on its own, not only the whole script, so an error in one block could not hide behind another.

## Challenges

1. **PL/SQL output did not show.** At first the blocks only printed `PL/SQL procedure successfully completed.` and no text. The `SET SERVEROUTPUT ON` line was in the script, but it is ignored when a single statement is run with Ctrl+Enter. Running the selected block with F5 (Run Script) fixed it.
2. **"not found" messages.** Ten blocks print "not found" (B2, B3, C1, C2, C3, D1, D3, E1, E3, F1). The assignment uses IDs such as course 110, employee 22 and student 1020, but the tables in my database use other ranges: courses 121–135, employees 81–213, students 1061–1110 and enrollments 395–469. `SELECT INTO` finds no row, raises `NO_DATA_FOUND`, and my handler prints the message. The PDF shows, for each of these blocks, the IDs that exist in my tables and the value to type (for example course 130 instead of 110, and employee 102 instead of 22).
3. **The difference between handled and unhandled errors.** In some blocks a missing row first ended in `ORA-01403: no data found`. Adding an `EXCEPTION WHEN NO_DATA_FOUND` handler made the block finish cleanly and print a clear message.
4. **Enrollment count.** The assignment says 75 enrollments, but my table has 70 (some IDs in the range are missing), so counts based on ENROLLMENTS can differ from the sample output.

## Lessons learned

- `DBMS_OUTPUT` needs the buffer switched on, and how a block is run in SQL Developer decides where the output goes.
- `SELECT INTO` expects exactly one row: none raises `NO_DATA_FOUND`, more than one raises `TOO_MANY_ROWS`.
- A comparison with NULL is never true, so in D1 the NULL test must come first in the CASE.
- Looking rows up by a stable value, such as the department name, made D2, E2 and G1 work without changes, while hard-coded IDs broke ten blocks.
- Plain SQL (G1) is shorter and easier to check than the PL/SQL loop (E2) when the job is only to aggregate.

## What I could do with more time

- Rebuild the five tables with the same IDs the assignment uses (courses 101–115, employees 1–40, students 1001–1050, enrollments 1–75), so every block runs with the IDs given in the task text.
- Or keep my data and add a small lookup step that finds the ID by name (for example the course called `Machine Learning`), so the blocks do not depend on fixed IDs.
- Use substitution variables (`&id`) or a variable at the top of each block, so the ID is changed in one place.
- Add a `TOO_MANY_ROWS` handler and a final `WHEN OTHERS` handler that prints `SQLERRM`.
- Add a short check script that compares the E2 and G1 results automatically.
