-- A1(a): Department summary - employees, salary bill, avg salary, course count
SELECT d.department_name,
d.location,
COUNT(e.employee_id) AS num_employees,
NVL(SUM(e.salary), 0) AS total_salary_bill,
ROUND(NVL(AVG(e.salary), 0), 2) AS avg_salary,
(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- A1(b): Departments whose total salary bill exceeds their budget
SELECT d.department_name, d.budget,
SUM(e.salary) AS total_salary_bill,
SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;