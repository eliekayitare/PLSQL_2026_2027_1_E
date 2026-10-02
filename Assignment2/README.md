# INSY 8311 - Assignment 2: PL/SQL Fundamentals

**Student:** Keza Edwina | **ID:** 28073
**Branch:** `28073_edwina_keza_assignment2`

## Files in this folder
- `28073_edwina_keza_assignment2.sql` - all queries and PL/SQL blocks (Sections A to G)
- `28073_edwina_keza_assignment2.pdf` - every query/block with a screenshot of its output
- `README.md` - this file

## How to run
1. Connect to XEPDB1 as the `lecturer` user in SQL Developer.
2. Open the `.sql` file and press **F5** (Run Script) so DBMS_OUTPUT shows in the Script Output tab.
3. The script begins with `SET SERVEROUTPUT ON SIZE UNLIMITED`.

## Approach
**Section A (SQL recap).** For the department summary I started from DEPARTMENTS and used a LEFT JOIN to EMPLOYEES so departments without employees still appear (English shows 0). `COUNT(e.employee_id)` counts real employees, so an empty department gives 0 instead of 1. The number of courses is a correlated subquery, so it is calculated per department row and does not multiply rows. For A1(b) I used GROUP BY with HAVING, because HAVING can filter on the group total (`SUM(salary) > budget`) while WHERE cannot.

**Section B (variables).** I used literal initial values in B1 and converted the BOOLEAN to text with a CASE before printing. In B2 I used `%TYPE` for single columns, and in B3 `%ROWTYPE` to hold a whole employee row, so no data types were guessed.

**Sections C and D (conditions).** IF/ELSIF/ELSE was used where conditions compare ranges (commission, seat availability, age). In D1 and D3 I used a searched CASE because each branch has its own condition. In D2 I used a simple CASE on `department_name`, plus a CASE expression inside PUT_LINE for the budget status. In C2 and D1 the order of the branches matters (NULL is tested first in D1).

**Section E (loops).** E1 uses a basic LOOP with `EXIT WHEN` at 15 credits. E2 uses an explicit cursor with a WHILE loop: one FETCH before the loop, `WHILE c_cs%FOUND`, and a FETCH at the end of each pass. E3 uses a numeric FOR loop over student IDs 1001 to 1010 with two CASE statements and counters.

**Section F (combined).** F1 combines %ROWTYPE, IF/ELSIF/ELSE, CASE and a FOR loop in one block. My pay-grade ranges are: grade 1 below 50,000; 2 from 50,000 to 64,999; 3 from 65,000 to 79,999; 4 from 80,000 to 94,999; 5 from 95,000 up.

**Section G.** One query returns the E2 figures using conditional `COUNT(CASE ...)` and `MAX(...) KEEP (DENSE_RANK FIRST ORDER BY salary DESC)` for the highest-paid employee.

## A1 explanation: why joining both tables gives wrong counts
If EMPLOYEES and COURSES were both joined to DEPARTMENTS in one query, every employee of a department would be paired with every course of that department. Computer Science would produce 16 employees x 10 courses = 160 rows, so counts and `SUM(salary)` would be multiplied by the number of courses. Using a LEFT JOIN for employees and a correlated subquery for courses keeps each count independent. *(Run the double join once yourself to confirm the 160 before you submit.)*

## Results check (E2 vs A1(a) vs G1)
For Computer Science, A1(a), E2 and G1 agree: 16 employees, salary bill 1,147,000, average 71,687.50, 5 high earners, 4 low earners, highest paid Amy Professor (102,000).

## Lessons learned
- PL/SQL still depends on correct SQL: every block relies on SELECT INTO or a cursor, and SELECT INTO fails if no row or more than one row is returned.
- NULL needs explicit handling (`NVL`, testing `IS NULL` first in a CASE), otherwise comparisons are never true.
- With a WHILE loop and a cursor, the FETCH must happen both before the loop and at the end of each pass, otherwise the loop skips a row or never ends.
- A BOOLEAN cannot be printed with DBMS_OUTPUT, so it must be converted to text.
- The same figures can come from SQL in one statement or from a PL/SQL loop; SQL is shorter, while PL/SQL is better for step-by-step logic.

## Challenges faced
*(Edit this section so it matches what really happened to you.)*
- My database data differs slightly from the install guide's INSERT scripts (for example Engineering's salary bill is 438,900 and course 103 has 9 enrollments), so I always read values from the tables instead of typing them, and checked results against my own output.
- Output in the Script Output panel scrolls, so I had to enlarge the panel to capture the full result of the longer blocks (E1, E2, E3, F1).
- *(Add one more real challenge here, e.g. a compile error you hit and how you fixed it.)*
