# INSY 8311 – Database Development with PL/SQL
## Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)

- **Student:** MUHIRE Daddy  
- **Student ID:** 29637  
- **Branch:** `29637_muhire_daddy_assignment2`  
- **Database Environment:** Oracle Database (`XEPDB1`, `LECTURER` schema)

---

## 1. Overview & Repository Contents

This folder (`Assignment2`) contains my SQL and PL/SQL solutions for Assignment 2 covering plain SQL aggregation, scalar variables, `%TYPE` and `%ROWTYPE` anchoring, conditional branching (`IF/ELSIF/ELSE` and `CASE`), loop constructs (basic `LOOP`, `WHILE`, and numeric/cursor `FOR` loops), and a combined employee profile report.

- `29637_muhire_daddy_assignment2.sql` – All SQL queries and PL/SQL anonymous blocks (Tasks A1 through G1) with task headers and inline comments.
- `29637_muhire_daddy_assignment2.pdf` – Report showing every query/block alongside its SQL Developer execution screenshot and verification results.
- `README.md` – Summary of my implementation approach, challenges encountered, and lessons learned.

---

## 2. Approach Used

1. **Schema Verification First:** Before running queries, I inspected `USER_TAB_COLUMNS` for `DEPARTMENTS`, `EMPLOYEES`, and `COURSES` to confirm exact column names and data types so that `%TYPE` and `%ROWTYPE` declarations matched the live `LECTURER` schema.
2. **Incremental Testing in Oracle SQL Developer:** I wrote and executed each task individually inside `29637_MUHIRE_Daddy_assignment2.sql` with `SET SERVEROUTPUT ON;` enabled, verifying each output before moving to the next section:
   - **Section A (SQL Recap):** Used a `LEFT JOIN` from `DEPARTMENTS` to `EMPLOYEES` combined with a correlated subquery on `COURSES` in `A1(a)` so departments with zero employees (such as `English`) or zero courses (such as `Engineering`) still appeared accurately. In `A1(b)`, used `GROUP BY` and `HAVING` to identify departments exceeding budget (`Computer Science`, over budget by `397,000`).
   - **Section B (Variables & Anchors):** Used explicit scalar declarations in `B1` (converting `BOOLEAN` to `'TRUE'`/`'FALSE'` text for `DBMS_OUTPUT.PUT_LINE`), `%TYPE` column anchors in `B2`, and `employees%ROWTYPE` in `B3` to compute tenure using `EXTRACT` and `MONTHS_BETWEEN`.
   - **Section C (Conditional Logic):** Applied multi-branch `IF / ELSIF / ELSE` logic to evaluate commission/salary tiers (`C1`), enrollment capacity thresholds (`C2`), and student age/cohort rules (`C3`).
   - **Section D (`CASE` Statements & Expressions):** Used searched `CASE` statements for score-to-grade mapping (`D1`) and job title ranking (`D3`), and combined a simple `CASE` statement with an inline `CASE` expression in `D2`.
   - **Section E (Loops):** Implemented a cursor-driven basic `LOOP` with `EXIT WHEN` (`E1`), an explicit cursor `WHILE` loop (`E2`), and a numeric `FOR` loop over student IDs `1001..1010` (`E3`).
   - **Section F & G (Combined Report & Set-Based Comparison):** Combined `%ROWTYPE`, `IF/ELSIF/ELSE`, searched `CASE`, and a cursor `FOR` loop in `F1` to generate the profile report for `employee_id = 5` (Tom Engineer), and cross-checked `E2` against `G1` and `A1(a)`.

### Why Joining `EMPLOYEES` and `COURSES` Together in `A1(a)` Produces Wrong Counts
Joining both `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in the same query creates a Cartesian product within each department—every employee row pairs with every course row for that department. As a result, `COUNT(e.employee_id)` and `SUM(e.salary)` get multiplied by the number of courses in that department (and course counts get multiplied by the number of employees), inflating both headcounts and total salary bills.

---

## 3. Challenges Faced

- **Column Name Differences (`ORA-00904: invalid identifier`):** Running the initial query on `EMPLOYEES` raised `ORA-00904` because the live `EMPLOYEES` table uses `DEPARTMENT_NAME` rather than `DEPARTMENT`, and `COURSES` uses `MAX_CAPACITY` rather than `MAX_STUDENTS`. Querying `USER_TAB_COLUMNS` resolved the mismatch and allowed updating `A1(a)`, `A1(b)`, `B2`, `C2`, `E2`, `F1`, and `G1`.
- **Printing `BOOLEAN` Values in PL/SQL:** `DBMS_OUTPUT.PUT_LINE` does not accept `BOOLEAN` arguments directly, which required converting the boolean condition in `B1` into a `VARCHAR2` string (`'TRUE'` / `'FALSE'`) prior to printing.
- **Session Output Buffer (`SET SERVEROUTPUT ON`):** During testing in SQL Developer, opening or resetting a worksheet session disabled server output by default, causing anonymous blocks to report `PL/SQL procedure successfully completed.` without displaying printed lines until `SET SERVEROUTPUT ON;` was re-run.
- **Cross-Checking Procedural vs. Set-Based Totals:** Ensuring the `WHILE` loop accumulator variables in `E2` matched the plain SQL results in `A1(a)` and `G1` (`16` employees, `RWF 1,147,000` total salary bill, `RWF 71,687.50` average salary, and top earner `Amy Professor` at `RWF 102,000`) required careful initialization of counters and cursor fetch placement before and inside the `WHILE` loop.

---

## 4. Lessons Learned

- **Schema Anchoring Prevents Type Mismatches:** Declaring variables with `%TYPE` and `%ROWTYPE` keeps PL/SQL blocks resilient to column length or precision changes and eliminates guesswork when fetching rows with `SELECT INTO`.
- **SQL vs. PL/SQL Trade-offs (`G1` vs. `E2`):** Plain set-based SQL (`G1`) is cleaner and faster for summary reporting because Oracle executes aggregations in a single SQL engine pass without PL/SQL-to-SQL context switching. PL/SQL loops (`E2`, `F1`) are best reserved for multi-step procedural logic, custom formatting, or row-by-row business rules.
- **Avoid Multi-Child Fan-Out Joins:** Aggregating independent one-to-many relationships (`DEPARTMENTS -> EMPLOYEES` and `DEPARTMENTS -> COURSES`) requires separate pre-aggregation or a correlated subquery to prevent row duplication.
- **Cursor Loop Discipline:** In `WHILE` loops over explicit cursors, performing an initial `FETCH` before entering `WHILE cursor%FOUND LOOP` and a second `FETCH` at the bottom of the loop prevents off-by-one counts and infinite loops.