# PL/SQL Assignment 2

## Student Information
- **Name:** SINGIZWA Benitha
- **ID:** 27908
- **Branch:** 27908_Singizwa_benitha_Assignment2
## Approach

For this assignment, I used Oracle PL/SQL anonymous blocks to solve each task. 
Section A required plain SQL queries with LEFT JOIN and correlated subqueries. 
Sections B through E required PL/SQL blocks using variables, %TYPE, %ROWTYPE, 
SELECT INTO, IF/ELSIF/ELSE, CASE statements, and all three loop types.

I declared variables using %TYPE and %ROWTYPE wherever they held column values 
to ensure type safety and avoid guessing data types. All values were retrieved from the database instead of hardcoded.

## Lessons Learned

1. **%ROWTYPE simplifies fetching entire rows** - Instead of declaring many individual variables, %ROWTYPE lets me fetch a complete row and access columns with dot notation.
2. **CASE statements are powerful** - Both simple CASE (on a single expression) and searched CASE (with multiple conditions) made complex conditional logic much cleaner than nested IF statements.
3. **DBMS_OUTPUT cannot print BOOLEAN** - I had to convert BOOLEAN to text 
   before printing in Task B1.
3. **Basic LOOP vs WHILE vs FOR** - Each loop type has its place: basic LOOP with EXIT WHEN for condition-based termination, WHILE for cursor processing,and FOR for numeric ranges.

## Challenges Faced

1. **Task E1 - Basic LOOP exit condition** - Ensuring the loop exits at the 
   right time (when total credits >= 15) required careful placement of the 
   EXIT WHEN statement.

2. **Section A - JOIN vs correlated subquery** - I learned that joining 
   EMPLOYEES and COURSES to DEPARTMENTS in the same query would multiply 
   rows (Cartesian product), giving wrong counts. The solution was to use 
   a LEFT JOIN for employees and a correlated subquery for courses.

## How to Run

1. Connect to XEPDB1 as the lecturer user in SQL Developer
2. Run `SET SERVEROUTPUT ON;`
3. Execute each block in order
4. Check the DBMS Output panel for results
    
   

