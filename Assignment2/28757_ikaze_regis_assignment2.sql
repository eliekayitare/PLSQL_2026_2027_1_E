-- ===============================================================================
-- A1(a): Department report — employees, salary bill, avg salary and course count
-- ===============================================================================
select 
d.department_name,
d.location,
count(e.employee_id) as employee_count,
nvl(sum(e.salary), 0) as total_salary_bill,
nvl(round(avg(e.salary), 2), 0) as avg_salary,
(select count(*)
from courses c
where c.department = d.department_name) as course_count
from departments d
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;










-- ===================================================================
-- A1(b): Departments whose total salary bill goes beyond their budget
-- ===================================================================
select
d.department_name,
d.budget,
sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e
on e.department = d.department_name
group by
d.department_name,
d.budget
having
sum(e.salary) > d.budget
order by
amount_over_budget desc;