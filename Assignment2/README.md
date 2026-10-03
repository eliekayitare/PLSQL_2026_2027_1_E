INSY 8311 – Assignment 2
Student
Name: Djamaladine Salim
Student ID: 25962
Branch: `[student_id_firstname_lastname_assignment2]`
Approach
The assignment was implemented using the required Oracle SQL and PL/SQL constructs. Section A uses plain SQL. Sections B–F use anonymous PL/SQL blocks with `DBMS_OUTPUT.PUT_LINE`, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, `IF/ELSIF/ELSE`, `CASE`, a basic `LOOP`, a `WHILE` loop, and a numeric `FOR` loop. Section G provides the SQL equivalent of the Computer Science salary report.
The code avoids hardcoding values that should be derived from the database. Values such as employee IDs, course IDs, and student IDs are used only where the assignment explicitly provides them.
Important implementation notes
Run `SET SERVEROUTPUT ON` before testing the PL/SQL blocks.
The exact numeric output depends on the student's XEPDB1 database contents.
The PDF report must contain the executed code and screenshots of the actual output from the student's database.
The pay-grade ranges for F1 are documented directly in the SQL file as required by the assignment.
A1 explanation
Employees and courses are both related to departments, but joining both child tables in one query can create a multiplication of rows. For example, a department with several employees and several courses can produce one joined row for each employee-course combination, causing `COUNT` and `SUM` values to be inflated. The required `LEFT JOIN` plus correlated course-count subquery avoids that multiplication.
Lessons learned
PL/SQL combines SQL statements with procedural logic such as variables, conditions, and loops.
`%TYPE` and `%ROWTYPE` allow variables and records to follow the database column definitions instead of manually guessing data types.
`CASE` is useful for converting database values into readable categories.
Loops are useful when processing rows procedurally, while SQL aggregation is usually more compact for summary calculations.
Challenges faced
Ensuring every task used the exact construct requested by the lecturer.
Formatting `DBMS_OUTPUT` so that the output is readable and follows the assignment examples.
Keeping calculated values database-driven instead of hardcoding them.
Verifying that the procedural E2 result agrees with the SQL result in G1.
Git submission checklist
[ ] Clone the class repository, not fork it.
[ ] Create the required assignment branch.
[ ] Keep all assignment work on that branch.
[ ] Commit incrementally with clear messages.
[ ] Push the branch to the class repository.
[ ] Do not push to `main`.
[ ] Do not create a pull request merging into `main`.
[ ] Include the Assignment2 folder containing the `.sql`, `README.md`, and PDF report.