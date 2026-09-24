-- Executing a bulk update to bump the salary of all Engineering department staff by five percent.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';











