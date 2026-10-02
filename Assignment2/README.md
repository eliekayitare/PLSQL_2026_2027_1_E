# PLSQL_2026_2027_1_E 
Names:ISIMBI Kabera Ghislaine
ID:28036

# INTRODUCTION

These queries were written in Visual Studio Code and tested using oracle SQL Developer. the queries are organized into sections A,B,C,D,E and F. The following are the steps explain how to run each section.

# Section A 

## A1(a) - Department Summary

### Approach

I used the `DEPARTMENTS` table as the main table and used a `LEFT JOIN` with the `EMPLOYEES` table. This allowed me to include all departments, even departments that do not have employees.

I used `COUNT()` to count employees, `SUM()` to calculate the total salary bill, and `AVG()` with `ROUND()` to calculate the average salary to two decimal places. I also used `NVL()` so that departments without employees would display zero instead of NULL.

For the number of courses, I used a correlated subquery on the `COURSES` table. The subquery counts courses whose department matches the department currently being processed.

### Testing and Observation

I ran the query in Oracle SQL Developer using the lecturer's database schema. The query executed successfully and returned the department summary with the required employee and course information.

I checked the results to make sure that all departments were included and that the salary totals and course counts were displayed correctly.


## A1(b) - Departments Over Budget

### Approach

For this task, I joined the `DEPARTMENTS` and `EMPLOYEES` tables using the department name. I used `SUM()` to calculate the total salary bill for each department and subtracted the department budget from the salary bill to calculate the amount over budget.

I used `GROUP BY` to calculate the results separately for each department and `HAVING` to display only departments where the total salary bill was greater than the department budget.

### Testing and Observation

I ran the query in Oracle SQL Developer and checked the returned departments. The query displayed only departments whose total salary bill was greater than their allocated budget.

## Lessons Learned

From Section A, I learned how to use `LEFT JOIN`, aggregate functions, `GROUP BY`, `HAVING`, and correlated subqueries. I also learned why related tables containing multiple records should be handled carefully when calculating counts and totals.

## Challenges Faced

One challenge was understanding why a direct join between employees and courses could produce incorrect totals.

