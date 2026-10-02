## Section A: SQL Recap

### Task A1(a): Department Summary Report
**What I did:** 
- Wrote a query to pull department stats, including employee counts and salary totals.
- Used a `LEFT JOIN` for the employees so departments like 'English' (which has no employees in our data) wouldn't disappear from the results.
- Used a correlated subquery for the course count. I did this because if I had joined the `COURSES` table directly in the `FROM` clause, it would have multiplied the rows and messed up the employee count.
- Verified the output matches the expected 6 departments, ordered by the highest salary bill.

**Screenshot:**  
![A1a Results](Screenshoots/A1a.png)

### Task A1(b): Departments Over Budget
**What I did:** 
- Wrote a query using `GROUP BY` and `HAVING` to find departments spending more than their budget.
- Calculated the exact difference (`amount_over_budget`) to see how far over they are.
- Checked the math manually for the returned rows to ensure the subtraction was correct.

**Screenshot:**  
![A1b Results](Screenshoots/A1b.png)

### Why we cannot join EMPLOYEES and COURSES in the same query:
*If we join **DEPARTMENTS** to both **EMPLOYEES** and **COURSES** in the same FROM clause, it creates a Cartesian product. For example, if a department has 10 employees and 5 courses, a standard JOIN would multiply them and return 50 rows instead of the correct counts. This is why we must use a correlated subquery for one of the counts to keep the aggregation accurate.*

---

## Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

### Task B1: Variable Declaration and Boolean Handling
**What I did:** 
- Declared four variables with different data types, including a BOOLEAN.
- Learned that `DBMS_OUTPUT.PUT_LINE` throws an error if you try to print a BOOLEAN directly. I solved this by using a simple `IF/ELSE` block to convert the boolean value into a 'TRUE' or 'FALSE' string before printing.
- Verified the output matched the exact layout requested, including the date format.

**Screenshot:**  
![B1 Results](Screenshoots/B1.png)

### Task B2: SELECT INTO with %TYPE
**What I did:** 
- Used `%TYPE` to declare variables for the course name, instructor, credits, and max students. This is much safer than hardcoding `VARCHAR2(100)` because if the table structure changes, my code won't break.
- Used `SELECT INTO` to pull the data for course 110 (Machine Learning).
- Added an `IF` condition to check if `max_students <= 25`. Since Machine Learning has 20 seats, the 'Limited seats available!' message printed correctly.

**Screenshot:**  
![B2 Results](Screenshoots/B2.png)

### Task B3: Fetching a Full Row with %ROWTYPE
**What I did:** 
- Used `%ROWTYPE` to create a record variable that holds an entire row from the `EMPLOYEES` table. This saved me from declaring 10 separate variables for Amy's data.
- Accessed the specific columns using dot notation (like `v_emp.salary`).
- Calculated her years of service using `TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12)`. The output correctly showed she was hired in 2014 and has worked for [insert number] years.

**Screenshot:**  
![B3 Results](Screenshoots/B3.png)