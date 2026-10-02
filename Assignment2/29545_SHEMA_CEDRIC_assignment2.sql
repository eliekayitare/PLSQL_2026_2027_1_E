-- ===========================================
-- TASK A1(a): Department overview
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- It provides a complete summary of all the departments.
-- 1. LEFT JOIN allows inclusion of departments that do not have any employee at all (aggregates to 0/NULL).
-- 2. NVL deals with NULL aggregates of departments that do not have any employee.
-- 3. Correlated subquery calculates number of courses in each department individually.

SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                AS num_employees,
       NVL(SUM(e.salary), 0)               AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)     AS avg_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: SHEMA CEDRIC | ID: 29545
-- ===========================================
-- Determines which departments have the combined payroll of their employees greater than their budgeted amount.
-- 1. INNER JOIN ensures that only those departments with active payroll of employees are selected.
-- 2. GROUP BY aggregates base measures for each department.
-- 3. HAVING uses aggregate functions to narrow down the results based on SUM condition.

SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

