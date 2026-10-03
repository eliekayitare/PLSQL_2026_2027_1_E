# AUCA SQL and PL/SQL Assignment

## Student Information

**Student Name:** Keza Uluat Kendra  
**Student ID:** 29083

## Approach Used

I worked through the assignment task by task and ran each SQL query or PL/SQL block separately in Oracle to check whether it produced the expected result. After checking the individual tasks, I ran the complete script using F5 and checked the outputs again.

I compared related tasks where possible. For example, the Computer Science results in E2 and G1 matched the Computer Science department row from A1(a), with 16 employees and a total salary bill of RWF 1,147,000. I also checked that the five performance counts in E3 added up to 10 students.

## Why I Did Not Join Employees and Courses Directly

Joining `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in the same query can repeat employee rows when a department has multiple courses, and it can also repeat course rows when there are multiple employees. This causes aggregate functions such as `COUNT` and `SUM` to count repeated rows, giving incorrect employee counts and salary totals. I therefore used a correlated subquery to count courses separately so that the employee rows were not multiplied by the course rows.

## Lessons Learned

### 1. Handling NULL in D1

In D1, I placed the `NULL` check first because a `NULL` score would not satisfy comparisons such as `score >= 90` and would otherwise fall through to the `ELSE` condition and be classified as `F`. In my actual run with enrollment 5, the score was 80, so the computed grade was `B` and the output showed **Grade match: YES**.

### 2. COUNT(e.employee_id) in A1(a)

I learned why I used `COUNT(e.employee_id)` instead of `COUNT(*)` in A1(a). Because I used a `LEFT JOIN`, a department with no employees still appears in the result, but its employee columns are `NULL`. Counting `employee_id` therefore gives 0 employees instead of counting the department row as an employee.

### 3. FETCH in the E2 WHILE Loop

E2 helped me understand where the `FETCH` statements should be placed in a `WHILE` loop. I used one `FETCH` before the loop to get the first row, then another `FETCH` at the end of the loop to get the next row. This allows the loop to continue while `%FOUND` is TRUE.

### 4. Matching E2 and G1

I learned that the same database result can sometimes be produced using different approaches. E2 uses PL/SQL with a cursor and a loop, while G1 uses a normal SQL query to calculate the same salary statistics.

## Challenges Faced

One challenge I faced was handling `NULL` commission values in C1. Adding a `NULL` commission directly to the salary could make the total potential earnings `NULL`. I solved this by using `NVL(v_emp.commission_pct, 0)` so that a missing commission is treated as zero.

Another challenge was making sure the conditions in D1 were checked in the correct order. I placed the `NULL` condition first because a `NULL` score would not satisfy the grade comparisons. My actual run with enrollment 5 had a score of 80 and produced a computed grade of `B` with **Grade match: YES**.

I also had to carefully check the E2 cursor loop because the position of the first and last `FETCH` affects whether all employees are processed. I tested the output and compared the result with G1 to verify that the salary calculations were correct.

## Tie-Breaking in E2 and G1

In E2, I used the employee ID order and only replaced the highest-paid employee when a salary was strictly greater than the current highest salary. Therefore, if two employees have the same highest salary, the first employee encountered is kept.

I used the same tie-breaking idea in G1 so that both approaches return one name consistently when there is a tie for the highest salary.

## Conclusion

This assignment helped me understand how SQL and PL/SQL can solve database problems using different approaches. Testing the blocks individually and then checking the complete script helped me find and correct problems and verify that my results were consistent.
