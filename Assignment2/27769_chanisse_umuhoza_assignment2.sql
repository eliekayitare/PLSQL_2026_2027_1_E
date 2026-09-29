Section A: SQL Recap



 TASK A1(a): Department Summary
 Student: Umuhoza Chanisse | ID: 27769


 This query displays every department, including departments
 that do not have any employees.
 The LEFT JOIN keeps all departments in the result.
 COUNT, SUM, and AVG are used to calculate employee statistics.
 NVL changes NULL salary results to 0 for departments without employees.
 The correlated subquery counts the courses offered by each department.
 The results are ordered by total salary bill from highest to lowest.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC;