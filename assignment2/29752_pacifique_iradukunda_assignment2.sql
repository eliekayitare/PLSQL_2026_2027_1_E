--==========================================
--SECTION A:SQL Recap
--Student: IRADUKUNDA Pacifique 29752
--==========================================
--A1.(a) For every department in DEPARTMENTS, show the department name, location,
--number of employees, total salary bill, average salary (rounded to 2 decimal places) and the
--number of courses the department offers. Match EMPLOYEES.department and
--COURSES.department to DEPARTMENTS.department_name. Departments with no
--employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees
--and a correlated subquery for the course count, and order the result by total salary bill, highest first.

select d.department_name, d.location, count(e.employee_id) as total_employees,
nvl(sum(e.salary), 0) as total_salary_bill, round(avg(e.salary), 2) as average_salary,
(select count(*) from courses c where c.department = d.department_name) as 
number_of_courses from departments d left join employees e on e.department = d.department_name
group by d.department_name, d.location order by total_salary_bill desc;

--A1.(b) Using GROUP BY and HAVING, list only the departments whose total salary bill
--is greater than their budget, showing department name, budget, total salary bill and the amount
--over budget.

select d.department_name, d.budget, sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget from DEPARTMENTS d join employees e
on e.department = d.department_name group by department_name,d.budget having sum(e.salary)> d.budget;