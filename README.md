# Assignment 2: PL/SQL Fundamentals

**Student Name:** Leon Christian  
**Student ID:** 26478  
**Branch:** 26478_leon_christian_assignment2  
**Course:** INSY 8311 – Database Development with PL/SQL  

---

## Section A: SQL Recap Explanation

**Why joining EMPLOYEES and COURSES to DEPARTMENTS in the same query gives wrong counts:**
If you join the DEPARTMENTS table to both the EMPLOYEES and COURSES tables in a single FROM clause, it creates a Cartesian product (fan-out). For example, if the "Computer Science" department has 16 employees and 4 courses, a standard JOIN multiplies them and returns 64 rows instead of the correct individual counts. To prevent this row multiplication, I used a LEFT JOIN for the employees and a correlated subquery to count the courses independently.

---

## Approach and Testing Process

For this assignment, I transitioned from standard SQL to PL/SQL anonymous blocks. My general approach for each task was:
1. Write the underlying SQL query first to ensure the logic was correct.
2. Wrap it in a PL/SQL block, declaring variables using `%TYPE` and `%ROWTYPE` to ensure data type safety.
3. Use `DBMS_OUTPUT.PUT_LINE` to print the results, making sure to run `SET SERVEROUTPUT ON;` at the start of the script.
4. Verify the output by comparing the PL/SQL results against my plain SQL queries (especially for the salary reports in Section E and G).

---

## Challenges Faced

*   **Challenge 1: The BOOLEAN printing error in Task B1**
    When I first wrote the block for Task B1, I tried to print the `v_is_heavy` BOOLEAN variable directly using `DBMS_OUTPUT.PUT_LINE`. It threw a compilation error because PL/SQL doesn't implicitly convert booleans to strings for output. I had to fix it by adding a quick IF/ELSE block to convert the boolean into 'TRUE' or 'FALSE' text before printing it.

*   **Challenge 2: The ORA-00937 error in Task G1**
    For the final SQL recap task, I kept getting an `ORA-00937: not a single-group group function` error. I was trying to mix aggregate functions like `COUNT()` and `SUM()` with a subquery to get the highest-paid employee's name in the same SELECT statement. I realized Oracle doesn't like mixing aggregates and scalar subqueries like that without a GROUP BY. I had to research and use the `KEEP (DENSE_RANK FIRST...)` syntax to fix it and get the single-row output.

*   **Challenge 3: Infinite loop in Task E2**
    When I first ran my WHILE loop for the department salary report, it ran forever and crashed my client. I realized I had put the `FETCH` statement at the beginning of the loop to get the first row, but I forgot to put another `FETCH` at the very end of the loop body. Because of that, it kept processing the exact same first row infinitely. Adding the second fetch fixed it.

---

## Lessons Learned

1.  **The power of %TYPE and %ROWTYPE:** 
    At first, I was tempted to just declare variables as `VARCHAR2(100)` or `NUMBER`. But I learned that using `%TYPE` and `%ROWTYPE` makes the code much safer. If the database schema changes later (like if a name column gets longer), my PL/SQL block won't break because it automatically adapts to the table structure.

2.  **Set-based SQL vs. Row-by-row PL/SQL:** 
    Comparing Task E2 (the WHILE loop) with Task G1 (the plain SQL query) was a huge eye-opener. The plain SQL query did the exact same math and reporting in just one block of code, whereas the PL/SQL loop took about 30 lines. It taught me that I should only use PL/SQL loops when I need to do complex, row-by-row processing or formatting, not just for basic aggregation.

3.  **Understanding the difference between Simple and Searched CASE:**
    In Section D, I finally understood when to use which CASE statement. I learned that a "Simple CASE" is best when you are just checking one specific variable against exact matches (like the department names in Task D2), but a "Searched CASE" is necessary when you need to evaluate different conditions or ranges (like the salary grades in Task F1).

---

## Files Submitted

1.  **26478_leon_christian_assignment2.sql** - Contains all SQL and PL/SQL blocks with explanatory comments.
2.  **26478_leon_christian_assignment2.pdf** - PDF report containing the code and screenshots of the `DBMS_OUTPUT` for every task.
3.  **readme.md** - This file describing my approach, challenges, and lessons learned. 