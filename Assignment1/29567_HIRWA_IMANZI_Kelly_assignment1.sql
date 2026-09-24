-- Combining department details, the manager's name, and a sub-grouped count of how many staff members belong to that department
SELECT d.department_name, 
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;










