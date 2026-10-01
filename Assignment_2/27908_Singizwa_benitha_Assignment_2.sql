--------------------------------------------------------------------------------
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2
-- Names:  Singizwa Benitha
-- ID: 27908
--------------------------------------------------------------------------------
--SECTION A: PL/SQL RECAP
--------------------------------------------------------------------------------    
-- TASK A1(a): Department overview
SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

-- TASK A1(b): Departments over budget
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
