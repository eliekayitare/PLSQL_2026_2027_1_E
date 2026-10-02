-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Student ID: 28036
-- Student Name: Isimbi Kabera Ghislaine
-- Assignment 2
-- ============================================================

--A1:DEPARTMENT SUMMARY
SELECT
    departments.department_name,departments.location,
    COUNT(employees.employee_id) AS number_of_employees,
    NVL(SUM(employees.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(employees.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*) FROM courses 
        WHERE courses.department = departments.department_name
    ) AS number_of_courses
FROM departments LEFT JOIN employees 
    ON employees.department = departments.department_name
GROUP BY
    departments.department_name,departments.location
ORDER BY
    total_salary_bill DESC;
--A2:DEPARTMENTS OVER BUDGET
SELECT
    departments.department_name,departments.budget,
    SUM(employees.salary) AS total_salary_bill,
    SUM(employees.salary) - departments.budget AS amount_over_budget
FROM departments JOIN employees 
    ON employees.department = departments.department_name
GROUP BY
    departments.department_name,departments.budget
HAVING
    SUM(employees.salary) > departments.budget;
