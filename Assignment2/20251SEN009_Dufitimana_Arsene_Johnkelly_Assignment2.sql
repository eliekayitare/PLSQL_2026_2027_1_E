/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course: INSY 8311 – Database Development with PL/SQL
   Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
   
   Student ID   : 20251SEN009
   Student Name : Dufitimana Arsene Johnkelly
   Branch Name  : 20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment2
   Target DB    : Oracle Database (XEPDB1)
========================================================================================= */

SET SERVEROUTPUT ON;


-- =========================================================================================
-- SECTION A: SQL Recap (Plain SQL)
-- =========================================================================================

-- ===========================================
-- TASK A1(a): Multi-Department Statistics
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Table: DEPARTMENTS d LEFT JOIN EMPLOYEES e ON d.department_name = e.department
 * - Number of employees: COUNT(e.employee_id) (returns 0 for departments with no employees).
 * - Total salary bill: NVL(SUM(e.salary), 0) handles null sums for zero-employee departments.
 * - Average salary: NVL(ROUND(AVG(e.salary), 2), 0) computes rounded average.
 * - Number of courses: Scalar correlated subquery (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name)
 *   avoids a Cartesian product between employees and courses within the same department.
 * - Sorting: ORDER BY total_salary_bill DESC (highest total salary first).
 */
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS num_courses
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Over-Budget Departments Filter
-- Student: Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Logic & Approach:
 * - Tables: DEPARTMENTS d JOIN EMPLOYEES e ON d.department_name = e.department
 * - Grouping: GROUP BY d.department_id, d.department_name, d.budget
 * - Aggregation: SUM(e.salary) calculates the total salary expenditure.
 * - Post-filter: HAVING SUM(e.salary) > d.budget isolates departments whose payroll exceeds their budget.
 * - Projection: department_name, budget, total_salary_bill, and (total_salary_bill - budget) AS amount_over_budget.
 */
SELECT 
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    (SUM(e.salary) - d.budget) AS amount_over_budget
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
