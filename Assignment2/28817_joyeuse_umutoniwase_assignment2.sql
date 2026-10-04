

SET SERVEROUTPUT ON;
--SECTION A:

-- TASK A1(a): Department Summary

SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
       (
           SELECT COUNT(*)
           FROM courses c
           WHERE c.department = d.department_name
       ) AS course_count
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


