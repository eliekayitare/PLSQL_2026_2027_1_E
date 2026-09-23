-- A1) List of students with GPA >= 3.5, showing first name, last name, email only, in descending order of their GPA.

select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;



-- A2) List of Computer Science courses with 4 credits while showing course name, code, and instructor.

select course_name, course_code, instructor
from   courses
where  department = 'Computer Science'
and    credits = 4;



-- A3) Classify every student by GPA standing into Honors (>=3.7), Good (3.0-3.69), Probation (<3.0)

select first_name, last_name,
case
when gpa >= 3.7 then 'Honors' 
when gpa between 3.0 and 3.69 then 'Good' 
else 'Probation'                       
end as standing
from students;




-- A4)list of Students with email.com domain who enrolled on or after 2024-01-01. Showing name and enrollment date, sorted by enrollment date.

select first_name, last_name, enrollment_date
from students
where email like '%@email.com'
and enrollment_date >= date '2024-01-01'
order by enrollment_date;



-- B1) Average salary per department, rounded to 2 decimal points, descending

select department,
round(avg(salary), 2) as avg_salary
from employees
group by department 
order by avg_salary desc;



-- B2) Enrollment count per course, including zero-enrollment courses and Sorting by count descending.

select c.course_name,
count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e on c.course_id = e.course_id 
group by c.course_id, c.course_name
order by enrollment_count desc;



-- B3) Courses with more than 5 enrollments using HAVING.

select c.course_name,
count(*) as enrollment_count
from courses c
join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
having count(*) > 5
order by enrollment_count desc;



-- B4) Each student's average score across enrollments with non-NULL score. Rounded to 1 decimalpoint.

select s.first_name || ' ' || s.last_name as full_name,
round(avg(e.score), 1) as avg_score
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
order by full_name;




-- B5) Highest, lowest and average GPA of all students.

select max(gpa) as max_gpa,
min(gpa) as min_gpa,
round(avg(gpa), 2) as avg_gpa
from students;




-- C1) Each enrollment as student full name, course name, and grade using Inner join across students, enrollmentsn and courses.

select s.first_name || ' ' || s.last_name as full_name, c.course_name, e.grade
from students s
join enrollments e on s.student_id = e.student_id
join courses c on e.course_id  = c.course_id
order by full_name;




-- C2) Every course with its department's budget using left join so courses without a matching department still appear.

select c.course_name, c.department, d.budget
from courses c
left join departments d on c.department = d.department_name
order by c.course_name;




-- C3) Each employee next to their manager's name using Self-join on employees and show 'No Manager' when there isn't one.

select e.first_name || ' ' || e.last_name as employee_name,
case when m.employee_id is null
then 'No Manager'
else m.first_name || ' ' || m.last_name
end as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id
order by employee_name;




-- C4) Students with no enrollments at all using left join + is null.

select s.student_id, s.first_name || ' ' || s.last_name as full_name
from students s
left join enrollments e on s.student_id = e.student_id
where e.student_id is null
order by full_name;




-- C5) Each department with its manager name and employee count.

select d.department_name,
case when m.employee_id is null then 'No Manager'
else m.first_name || ' ' || m.last_name
end as manager_name,
count(e.employee_id) as employee_count
from departments d
left join employees m on d.manager_id = m.employee_id
left join employees e on d.department_name = e.department
group by d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name
order by d.department_name;





-- D1) Students enrolled in PL/SQL Programming (CS202).Using subquery only.
-- =========================================
select first_name, last_name
from students
where student_id in (
  select student_id
  from enrollments
  where course_id in (
    select course_id
    from courses
    where course_code = 'CS202'
  )
);




-- D2) Courses whose average enrollment score is above the overall average using a correlated subquery for the per-course average.

select c.course_name
from courses c
where (select avg(e.score)
       from enrollments e
       where e.course_id = c.course_id)
      > (select avg(score)
         from enrollments)
order by c.course_name;



-- D3: Employee(s) earning the max salary in their own department using a correlated subquery.

select e.first_name, e.last_name, e.department, e.salary
from employees e
where e.salary = (
select max(e2.salary)
from employees e2
where e2.department = e.department)
order by e.department;




-- D4: Courses with zero enrollments ever. using not in with a subquery (no joins, no not exist).

select c.course_name
from courses c
where c.course_id not in (
select distinct e.course_id
from enrollments e)
order by c.course_name;





-- E1) Add advisor_id to students which is linking back to employees.Foreign key so advisor_id can only point at a real employee or stay NULL.

alter table students
add (advisor_id number references employees(employee_id));



-- E2) Giving every Engineering employee a 5% raise.

update employees
set salary = salary * 1.05
where department = 'Engineering';

commit;

select employee_id, first_name, last_name, salary
from   employees
where  department = 'Engineering'
order by employee_id;



-- E3)1) Preview which enrollments would be deleted.

select enrollment_id, student_id, course_id, grade, score, status
from   enrollments
where  status = 'Active'
and  grade  = 'C'
and  score  < 73;


-- E3)2) Delete those same enrollments.

delete from enrollments
where  status = 'Active'
and  grade  = 'C'
and  score  < 73;
  
select count(*) from enrollments;




-- E4)1) Create honor_roll view: students with GPA >= 3.7 by showing full name, GPA, and enrollment date while considering the highest GPA first.

create or replace view honor_roll as
select first_name || ' ' || last_name as full_name, gpa, enrollment_date
from students
where gpa >= 3.7
order by gpa desc;

--2) Query the view to check it.
select * from honor_roll;



-- F1) Rank students by GPA within each enrollment cohort using RANK() window function partitioned by enrollment_date.

select first_name || ' ' || last_name as full_name, enrollment_date, gpa,
rank() over (partition by enrollment_date order by gpa desc) as gpa_rank
from students
order by enrollment_date, gpa_rank;
  
  