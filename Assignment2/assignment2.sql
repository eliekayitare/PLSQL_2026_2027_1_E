---SECTION A: SQL Recap

  --NAME: IRANZI FIDELE
  --ID:29604
  
-- A1(a). For every department in DEPARTMENTS, show the department name, location, 
-- number of employees, total salary bill, average salary (rounded to 2 decimal places) 
-- and the number of courses the department offers. Order by total salary bill DESC.
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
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
    
-- A1(b). List only the departments whose total salary bill is greater than their budget, 
-- showing department name, budget, total salary bill and the amount over budget.
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget;

