-- =============================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 1
-- Student: KAJIBWAMI BARAKA Joel
-- Student ID: 26091
-- =============================================

-- SECTION A: Filtering, Sorting and Expressions
-- A1: Display students whose GPA is 3.5 or higher.
-- Results are ordered from the highest GPA to the lowest GPA.
-- Important: GPA is not requested as an output column, I use it for filtering and sorting
select first_name, last_name, email
from students where gpa >= 3.5
order by gpa;

-- A2: Display Computer Science courses that have exactly 4 credits
-- Only the requested course information is returned.
select course_name, course_code, instructor
from courses where department = 'Computer Science'
and credits = 4;

-- A3: Classify every student according to their GPA
-- Using a CASE expression creates the required standing column.
select first_name, last_name, gpa,
case
when gpa >= 3.7 then 'Honors'
when gpa >= 3.0 then 'Good'
else 'Probation'
end as standing from students;

-- A4: Display students whose email domain is email.com
-- and whose enrollment date is on or after 1-Jan-2024
-- The enrollment_date is taken from Students.
select first_name, last_name, enrollment_date
from students
where lower(email) like '%@email.com'
and enrollment_date >= DATE '2024-01-01'
order by enrollment_date;


-- SECTION B: Aggregation and Grouping
-- B1: Calculate the average salary of employees
-- in each department and round it to two decimal places.
-- ROUND command is used to display the average 
select department,
round(avg(salary),2) as Average_Salary
from employees group by department
order by Average_Salary;

-- B2: Count the number of enrollments for every course.
-- Left Join ensures that courses with zero enrollments are included
-- I use count(e.course_id) rather than count(*) because i want a course with no enrollment to have: 0
select c.course_name,
count(e.course_id) as Enrollment_count
from courses c left join enrollments e
on c.course_id = e.course_id
group by c.course_id, c.course_name
order by Enrollment_count;

-- B3: Display courses that have more than five enrollments.
-- Having filters the grouped results.
select c.course_name,
count(e.enrollment_id) as Enrollment_count
from courses c join enrollments e
on c.course_id = e.course_id
group by c.course_id, c.course_name
having count(e.enrollment_id) > 5
order by Enrollment_count;

-- B4: Calculate each student's average score across.
-- enrollments having a non-null score.
-- The WHERE condition excludes NULL scores before AVG is calculated.
select s.first_name||'  '||s.last_name as full_name,
round(avg(e.score),1) as average_score
from students s join enrollments e
on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
order by full_name;

-- B5: Calculate the highest, lowest and average GPA
-- for all students in one query.
select max(gpa) as highest_gpa,
min(gpa) as lowest_gpa,
round(avg(gpa),2) as average_gpa
from students;


-- SECTION C: Joins
-- C1: Display every enrollment with the student's full name,
-- course name and grade using Inner Join
select s.first_name||'  '||s.last_name as student_name, c.course_name, e.grade
from enrollments e inner join students s on e.student_id = s.student_id
inner join courses c on e.course_id = c.course_id;

-- C2: Display every course and the budget of its department.
-- Left Join ensures every course is included also it's keeps coourses even when no matching department exists.
select c.course_name, c.course_code, c.department, d.budget
from courses c left join departments d
on c.department = d.department_name;

-- C3: Display every employee and their manager.
-- Employees is joined to itself
-- Employees without managers display 'No Manager'.
select e.first_name||'  '||e.last_name as employee_name,
case
when m.employee_id is null then 'No Manager'
else m.first_name||'  '||m.last_name
end as manager_name from employees e
left join employees m on e.manager_id = m.employee_id;

-- C4: Find students who have no enrollment records.
-- Left Join keeps all students, and the null condition
-- identifies students without matching enrollments.
select s.first_name, s.last_name, s.email
from students s left join enrollments e
on s.student_id = e.student_id
where e.student_id is null;

-- C5: Display every department, its manager,
-- and the number of employees in that departments.
-- LeftJoin keeps departments even if they have zero employees.
select d.department_name,
case
when m.employee_id is null then 'No Manager'
else m.first_name||'  '||m.last_name
end as manager_name, count(e.employee_id) as employee_count
from departments d left join employees m
on d.manager_id = m.employee_id
left join employees e on e.department = d.department_name
group by d.department_name, m.employee_id, m.first_name, m.last_name
order by d.department_name;


-- Section D: Subqueries
-- The course and enrollment infotmation is obtained using subqueries.
select first_name, last_name
from students
where student_id in (select student_id from enrollments
where course_id = (select course_id from courses where course_code = 'CS202')
);

-- D2: Find courses whose average enrollment score
-- is higher than overall average enrollment score.
select c.course_name,
round(avg(e.score),2) as course_average_score
from courses c join enrollments e
on c.course_id = e.course_id
where e.score is not null
group by c.course_id, c.course_name
having avg(e.score) > (select avg(e2.score)
from enrollments e2 where e2.score is not null);

-- D3: Find employees who have the highest salary
-- within their own department.
-- The inner query is correlated with the outer employee.
select e.first_name, e.last_name, e.department, e.salary
from employees e where e.salary = (select max(e2.salary)
from employees e2 where e2.department = e.department);

-- D4: Find courses that have never had an enrollment
-- NOT IN is used with a subquery.
select course_name
from courses
where course_id not in (
select course_id
from enrollments
where course_id is not null);


-- SECTION E: Data Definition and Manipulation Language
-- It will help us to perform ALTER TABLE, UPDATE, DELETE and CREATE VIEW.
-- E1: Add advisor_id to STUDENTS.
-- alter command help us to locat the table where we want to modify
alter table students
add advisor_id number;
-- Then i add the foreign key
-- Make advisor_id reference EMPLOYEES.employee_id.
alter table students
add constraint fk_students_advisor
foreign key (advisor_id) references employees(employee_id);
-- Then i check that advisor_id exists.
desc students;

-- E2 verification: Display Engineering employees
-- before changing their salaries
select employee_id, first_name, last_name, department, salary
from employees
where department = 'Engineering';
-- Then i increase Engineering employee salaries by 5%
-- The command UPDATE help us to update some informations or data in a specific table
update employees
set salary = salary * 1.05
where department = 'Engineering';

COMMIT;

-- E3: Display the enrollments that will be deleted.
select * from enrollments
where status = 'Active' and grade = 'C' and score < 73;
-- Then let Delete Active enrollments with grade C and a score below 73 
-- by using the command 'DELETE'
delete from enrollments
where status = 'Active' and grade = 'C' and score < 73;

COMMIT;

-- E4: Create the HONOR_ROLL view containing
-- students with GPA of 3.7 or higher 
-- by using the command 'CREATE OR REPLACE'.
create view honor_roll as
select first_name||'  '||last_name as full_name, gpa, enrollment_date
from students where gpa >= 3.7;
-- Then let display the honor_roll ordered by GPA from highest to lowest.
--  by using the command 'ORDER BY'
select * from honor_roll
order by gpa;

-- SECTION F: Bonus
-- F1: Rank students by GPA within each enrollment_date cohort
select first_name||'  '||last_name as student_name, enrollment_date, gpa,
rank() over(partition by enrollment_date
order by gpa) as gpa_rank
from students order by enrollment_date,
gpa_rank;