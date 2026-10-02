# PLSQL_2026_2027_1_E 
# Assignment 2: PL/SQL Fundamentals

**Student Name:** Leon Christian  
**Student ID:** 26478  
**Branch:** 26478_leon_christian_assignment2  
**Course:** INSY 8311 – Database Development with PL/SQL  

---

## Section A: SQL Recap Explanation

**Why joining EMPLOYEES and COURSES to DEPARTMENTS in the same query gives wrong counts:**
If you join the DEPARTMENTS table to both the EMPLOYEES and COURSES tables in a single FROM clause, it creates a Cartesian product (also known as a fan-out). For example, if the "Computer Science" department has 16 employees and 4 courses, a standard JOIN will multiply them and return 64 rows instead of the correct individual counts. To prevent this row multiplication, I used a LEFT JOIN for the employees and a correlated subquery to count the courses independently.

---

## Approach and Testing Process

For this assignment, I transitioned from standard SQL to PL/SQL anonymous blocks. My general approach for each task was:
1. Write the underlying SQL query first to ensure the logic was correct.
2. Wrap it in a PL/SQL block, declaring variables using `%TYPE` and `%ROWTYPE` to ensure data type safety.
3. Use `DBMS_OUTPUT.PUT_LINE` to print the results, making sure to run `SET SERVEROUTPUT ON;` at the start of the script.
4. Verify the output by comparing the PL/SQL results against my plain SQL queries (especially for the salary reports in Section E and G).

---

## Challenges Faced

*   **Challenge 1: [INSERT A REAL CHALLENGE HERE]**
    *   *Example to replace:* "In Task B1, I initially tried to print the BOOLEAN variable directly, which threw an error. I had to learn that PL/SQL doesn't implicitly convert booleans to strings for `DBMS_OUTPUT`, so I added an IF/ELSE block to print 'TRUE' or 'FALSE'."
*   **Challenge 2: [INSERT ANOTHER REAL CHALLENGE HERE]**
    *   *Example to replace:* "In Task E2, my WHILE loop wasn't terminating correctly at first. I realized I forgot to put the `FETCH` statement at the very end of the loop body, which caused it to process the same row infinitely."

---

## Lessons Learned

1.  **The power of %TYPE and %ROWTYPE:** I learned that using `%TYPE` instead of hardcoding `VARCHAR2(100)` makes the code much more robust. If the database schema changes, the PL/SQL block won't break.
2.  **Set-based SQL vs. Row-by-row PL/SQL:** Comparing Task E2 (WHILE loop) and Task G1 (plain SQL) showed me that while PL/SQL is great for complex, row-by-row logic and formatting, plain SQL is much more efficient and concise for simple aggregations.
3.  **[INSERT ONE MORE LESSON YOU ACTUALLY LEARNED]**
    *   *Example to replace:* "I finally understood the difference between a simple CASE (matching a single variable) and a searched CASE (evaluating multiple different conditions)."

---

## Files Submitted

1.  **26478_leon_christian_assignment2.sql** - Contains all SQL and PL/SQL blocks with explanatory comments.
2.  **26478_leon_christian_assignment2.pdf** - PDF report containing the code and screenshots of the `DBMS_OUTPUT` for every task.
3.  **readme.md** - This file describing my approach, challenges, and lessons learned.