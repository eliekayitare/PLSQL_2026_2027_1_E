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
[WRITE THIS IN YOUR OWN WORDS! Example:] 
*If we join DEPARTMENTS to both EMPLOYEES and COURSES in the same FROM clause, it creates a Cartesian product. For example, if a department has 10 employees and 5 courses, a standard JOIN would multiply them and return 50 rows instead of the correct counts. This is why we must use a correlated subquery for one of the counts to keep the aggregation accurate.*