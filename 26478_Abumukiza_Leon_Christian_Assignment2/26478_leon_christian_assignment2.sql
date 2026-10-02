-- ============================================================================
-- Assignment 2: PL/SQL Fundamentals
-- Student: Leon Christian | ID: 26478
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- SECTION A: SQL Recap
-- ============================================================================

-- Task A1(a): Department Summary Report
-- Retrieves department details, employee counts, salary stats, and course counts. 
-- Uses a LEFT JOIN to ensure departments with no employees still appear. 
-- Uses NVL to handle null sums/averages. A correlated subquery is used for the 
-- course count to prevent row multiplication (Cartesian product) that would occur 
-- if we joined the COURSES table directly.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS num_employees,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
       (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- Task A1(b): Departments Over Budget
-- Identifies departments where the total salary bill exceeds the allocated budget. 
-- Groups the data by department and uses the HAVING clause to filter out any 
-- departments where the total salary is less than or equal to the budget.
SELECT d.department_name,
       d.budget,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       (NVL(SUM(e.salary), 0) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget;