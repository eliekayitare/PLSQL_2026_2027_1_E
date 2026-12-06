-- G1: Plain SQL equivalent of the E2 Computer Science salary report
WITH cs_employees AS (
SELECT first_name, last_name, salary,
MAX(salary) OVER () AS max_cs_salary
FROM employees
WHERE department = 'Computer Science'
),
top_earners AS (
SELECT LISTAGG(first_name || ' ' || last_name, ', ') WITHIN GROUP (ORDER BY first_name, last_name) AS highest_paid_name
FROM cs_employees
WHERE salary = max_cs_salary
)
SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(t.highest_paid_name) AS highest_paid_name,
    MAX(c.max_cs_salary) AS highest_paid_salary
FROM cs_employees c
CROSS JOIN top_earners t;