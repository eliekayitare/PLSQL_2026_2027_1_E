-- TASK A1: SQL Recap Queries
-- Student: Isano Manyovu Prince | ID: 29762
-- ===========================================
-- This task retrieves department summaries, employee counts, salary aggregations, 
-- and budget comparisons using joins, subqueries, group by, and having clauses.

-- Part (a): Department summary with employee counts, salary stats, and course counts
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- Part (b): Departments whose total salary bill exceeds their budget
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;