
        SECTION A: Filtering, sorting and expressions.
A1
select first_name, last_name, email
from students where gpa >= 3.5
order by gpa desc;
A2
select course_name, course_code, instructor 
from courses 
where department = 'Computer Science'
and credits = 4;
A3
select first_name || ' ' || last_name as student_name,
 case
 when gpa >= 3.7 then 'Honors'
 when gpa between 3.0 and 3.69 then 'Good'
 else 'Probation'
 end as standing
 from students;

A4
select first_name || ' ' || last_name as student_name, enrollment_date
from students
where email like '%@email.com'
and enrollment_date >= date '2024-01-01'
order by enrollment_date;

        SECTION B: Aggregation and grouping.
B1
select department, round(avg(salary), 2) as average_salary
from employees
group by department
order by average_salary desc;
B2
select c.course_name, count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e
on c.course_id = e.course_id
group by course_name
order by enrollment_count desc;
B3
select c.course_name, count(e.enrollment_id) AS enrollment_count
from courses c
join enrollments e
on c.course_id = e.course_id
group by c.course_name
having count(e.enrollment_id) > 5;
B4
select s.first_name || ' ' || s.last_name as student_name,
round(avg(e.score),1) as average_score
from students s
join enrollments e
on s.student_id = e.student_id
where e.score is not null
group by s.first_name, s.last_name;
B5
select max(gpa) as highest_gpa, min(gpa) as lowest_gpa,
round(avg(gpa),2) as average_gpa
from students;

         SECTION C: Joins.
C1
select s.first_name || ' ' || s.last_name as student_name,
c.course_name, e.grade
from students s
inner join enrollments e
on s.student_id = e.student_id
inner join courses c
on e.course_id = c.course_id;
C2
select c.course_name, d.budget
from courses c
left join departments d
on c.department = d.department_name;
C3
select e.first_name || ' ' || e.last_name as employee_name,
nvl(m.first_name || ' ' || m.last_name, 'No manager') as manager_name
from employees e
left join employees m
on e.manager_id = m.employee_id;
C4
select s.first_name, s.last_name
from students s
left join enrollments e
on s.student_id = e.student_id
where e.student_id is null;
C5
select d.department_name, m.first_name || ' ' || m.last_name as manager_name,
count(e.employee_id) as number_of_employees
from departments d
left join employees m
on d.manager_id = m.employee_id
left join employees e
on d.department_name = e.department
group by d.department_name, m.first_name, m.last_name;

        SECTION D: Subqueries.
D1
SELECT first_name,
last_name
FROM students
WHERE student_id IN(
SELECT student_id
FROM enrollments
WHERE course_id = ( 
SELECT course_id
FROM courses
WHERE course_code = 'CS202'
)
);
D2
SELECT c.course_name
FROM courses c
WHERE
(
SELECT AVG(e.score)
FROM enrollments e
WHERE e.course_id = c.course_id
)
>
(
SELECT AVG(score)
FROM enrollments
);
D3
select first_name, last_name, department, salary
from employees e
where salary =(
select max(salary)
from employees
where department = e.department);
D4
select course_name
from courses
where course_id not in(
select course_id
from enrollments
);

                 SECTION E:Data definition and manipulation.
E1
alter table students
add (
advisor_id number,
constraint fk_student_advisor
foreign key(advisor_id)
references employees(employee_id)
);
E2
update employees
set salary = salary * 1.05
where department = 'Engineering';
E3
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
E4
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7;

           SECTION F: Bonus.
F1
SELECT first_name || ' ' || last_name AS student_name, enrollment_date, gpa,
DENSE_RANK() OVER (
PARTITION BY enrollment_date
ORDER BY gpa DESC
) AS rank_position
FROM students;
