SET SERVEROUTPUT ON;

-- ============================================================
-- ASSIGNMENT 2: PL/SQL FUNDAMENTALS
-- Student: Hornella Murerwa | ID: 28229
-- Branch: 28229_hornella_murerwa_assignment2
-- Database: XEPDB1 | User: lecturer
-- ============================================================

-- ============================================================
-- TASK A1(a): Department SQL Summary
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- LEFT JOIN keeps every department, including departments with no employees.
-- The course count is calculated with a correlated subquery so that joining
-- EMPLOYEES and COURSES together does not multiply rows and inflate totals.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS course_count
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ============================================================
-- TASK A1(b): Departments Over Budget
-- Student: Hornella Murerwa | ID: 28229
-- ============================================================
-- GROUP BY creates one row per department. HAVING filters the grouped
-- results so that only departments whose salary bill exceeds budget remain.
SELECT d.department_name,
       d.budget,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(SUM(e.salary), 0) - d.budget AS amount_over_budget
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING NVL(SUM(e.salary), 0) > d.budget
ORDER BY amount_over_budget DESC;