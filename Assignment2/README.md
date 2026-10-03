# INSY 8311 – Assignment 2

## Student

- **Name:** Djamaladine Salim
- **Student ID:** 25962
- **Branch:** `25962_djamaladine_salim_assignment2`

## Approach

The assignment was implemented using the required Oracle SQL and PL/SQL constructs.

- **Section A:** Plain SQL
- **Sections B–F:** Anonymous PL/SQL blocks
- **Section G:** SQL equivalent of the Computer Science salary report

The PL/SQL sections use:

- `DBMS_OUTPUT.PUT_LINE`
- `%TYPE`
- `%ROWTYPE`
- `SELECT INTO`
- `IF / ELSIF / ELSE`
- `CASE`
- Basic `LOOP`
- `WHILE` loop
- Numeric `FOR` loop

The code avoids hardcoding values that should be derived from the database. Values such as employee IDs, course IDs, and student IDs are used only where the assignment explicitly provides them.

## Important Implementation Notes

- Run `SET SERVEROUTPUT ON` before testing the PL/SQL blocks.
- The exact numeric output depends on the student's XEPDB1 database contents.
- The PDF report contains the executed code and screenshots of the actual output from the student's database.
- The pay-grade ranges for F1 are documented directly in the SQL file as required by the assignment.

## A1 Explanation

Employees and courses are both related to departments, but joining both child tables in one query can create a multiplication of rows.

For example, a department with several employees and several courses can produce one joined row for each employee-course combination. This can cause `COUNT` and `SUM` values to be inflated.

The required `LEFT JOIN` plus correlated course-count subquery avoids that multiplication.

## Lessons Learned

1. PL/SQL combines SQL statements with procedural logic such as variables, conditions, and loops.
2. `%TYPE` and `%ROWTYPE` allow variables and records to follow database column definitions instead of manually guessing data types.
3. `CASE` is useful for converting database values into readable categories.
4. Loops are useful when processing rows procedurally, while SQL aggregation is usually more compact for summary calculations.

## Challenges Faced

- Ensuring every task used the exact construct requested by the lecturer.
- Formatting `DBMS_OUTPUT` so that the output is readable and follows the assignment examples.
- Keeping calculated values database-driven instead of hardcoding them.
- Verifying that the procedural E2 result agrees with the SQL result in G1.

## Git Submission Checklist

- [x] Clone the class repository, not fork it.
- [x] Create the required assignment branch.
- [x] Keep all assignment work on the assignment branch.
- [x] Commit the assignment files.
- [x] Push the branch to the class repository.
- [x] Do not push to `main`.
- [x] Do not create a pull request merging into `main`.
- [x] Include the `Assignment2` folder containing the SQL file, README, and PDF report.

## Assignment Files

The `Assignment2` folder contains:

1. `25962_djamaladine_salim_assignment2.sql`
2. `README.md`
3. `25962_djamaladine_salim_assignment2.pdf`
