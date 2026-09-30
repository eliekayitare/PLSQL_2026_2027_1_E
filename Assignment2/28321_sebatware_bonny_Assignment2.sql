--===============================================================================================
-- TASK A1: SQL RECAP
-- Student: SEBATWARE BONNY | ID: 28321
--===============================================================================================

--A1: This question keeps the SQL from Assignment 1 active. Write the two queries below as plain SQL (no PL/SQL).
--(a)For every department in DEPARTMENTS, show the department name, location, number of employees, total salary bill, average salary (rounded to 2 decimal places) and the number of courses the department offers. Match EMPLOYEES.department and COURSES.department to DEPARTMENTS.department_name. Departments with no employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees and a correlated subquery for the course count, and order the result by total salary bill, highest first.

SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

--(b) Using GROUP BY and HAVING, list only the departments whose total salary bill is greater than their budget, showing department name, budget, total salary bill and the amount over budget.

SELECT departments.department_name,  NVL(sum(employees.salary), 0) as Total_Salary_Bill,departments.budget, (SUM(employees.salary)-departments.budget) AS Amount_over_budget from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.budget
HAVING NVL(SUM(employees.salary), 0) > departments.budget
Order by total_salary_bill desc;
