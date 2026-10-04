-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student: Linda Rabia (29731)
-- Branch: 29731_linda_rabia_assignment2
-- Database: Oracle 21c XE, PDB: linda, Schema: lecturer
-- =====================================================================

SET SERVEROUTPUT ON;

-- =====================================================================
-- SECTION A: SQL RECAP
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK A1(a)
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------

-- Approach:
--   * EMPLOYEES are joined with a LEFT JOIN so departments with no
--     employees still appear (showing 0).
--   * COURSES are counted with a correlated subquery. A join would
--     multiply rows (Cartesian effect), so a subquery is used instead.
--   * NVL() turns NULLs from the LEFT JOIN into 0.
--   * Order by total salary bill descending.
-- ---------------------------------------------------------------------
SELECT d.department_name,
       d.location,
       NVL(e.employee_count, 0) AS num_employees,
       NVL(e.total_salary, 0) AS total_salary_bill,
       NVL(ROUND(e.avg_salary, 2), 0) AS avg_salary,
       (SELECT COUNT(*)
FROM courses c
WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN (
         SELECT department, COUNT(*) AS employee_count, SUM(salary) AS total_salary, AVG(salary) AS avg_salary
         FROM employees
         GROUP BY department
          )
         e ON e.department = d.department_name
ORDER BY total_salary_bill DESC;

-- ---------------------------------------------------------------------
-- TASK A1(b)
-- Student: Linda Rabia | ID: 29731
-- ---------------------------------------------------------------------
-- Using GROUP BY and HAVING, list only the departments whose total
-- salary bill is greater than their budget.
-- Shows: department name, budget, total salary bill, amount over budget.
-- ---------------------------------------------------------------------
SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;