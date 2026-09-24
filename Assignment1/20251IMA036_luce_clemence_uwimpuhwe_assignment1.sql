

A1
--list of students with gpa of 3.5 or higher, ordered from high gpa to low gpa.
select first_name, last_name, email, gpa
from students
where gpa>=3.5
order by gpa desc;

A2
-- List of all courses in computer science department with 4 credits, showing course name, course code and instructor.
select course_name, course_code, instructor
from courses
where department='Computer Science' and credits=4;

A3
-- Using CASE to produce a report of every student's name and a gpa categories.
select first_name, last_name,
    case 
        when gpa>=3.7 then 'Honors'
        when gpa>=3.0 and gpa<=3.69 then 'Good'
        else 'Probation'
    end as gpa_category
from students;

A4
-- List of students whose email domain is email.com and enrolled on or after 1-JAN-2024 showing name and enrollment date, sorted by enrollment date.
select first_name, last_name, enrollment_date
from students
where email like '%email.com' and enrollment_date>= date'2024-01-01'
order by enrollment_date asc;

B1
--list showing the department name and the average salry of its employees, rounded to two decimal places and ordered by salary_avg.
select department, round(avg(salary), 2) as salary_avg
from employees
group by department
order by salary_avg desc;

B2
--Show the course name and how many student enrolled in each course including courses with zero students ordered by enrollment_count desc.
select c.course_name, count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e on c.course_id=e.course_id
group by c.course_name
order by enrollment_count desc;

B3
--list only courses having 5 enrollments 
select c.course_name, count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e on c.course_id=e.course_id
group by c.course_name
having count(enrollment_id)>5
order by enrollment_count desc;

B4
--show their full name, their average score across all their enrollments, but only include students who have at least one enrollment with a non null score rounded to 1 decimal place
select s.first_name|| ' ' || s.last_name as full_name, round(avg(e.score),1) as avg_score
from students s
join enrollments e on s.student_id=e.student_id
group by s.student_id, s.first_name, s.last_name
having count(e.score)>=1;

B5
--show the highest, lowest and avg gpa for all students
select max(gpa) as Highest_gpa, min(gpa) as Lowest_gpa, avg(gpa) as avg_gpa 
from students;

C1
--list the student name, course name and grade. use inner join for the 3 tables.
select s.first_name|| ' ' ||s.last_name as student_name, c.course_name, e.grade
from students s
inner join enrollments e on s.student_id=e.student_id
inner join courses c on c.course_id=e.course_id;

C2
-- lsit every course together with the department's budget for the department that offers it include nulls.
select c.course_name, d.budget
from courses c
left join departments d on c.department=d.department_name;

C3
-- list every employee's name next to their manager's name. where no manager show 'no manager' instead of null. 
--challenge: the employees with no mananger kept showing nothing instead of showing "no manager", i used the lenght query and found that they had spaces instead of being empty. i did research and removed the spaces.
select e.first_name|| ' ' ||e.last_name as employee_name, nvl(m.first_name|| ' ' ||m.last_name, 'No manager') as manager_name
from employees m
left join employees m on e.manager_id=m.employee_id;

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
--i used length to check the number of characters but the results still showed null
SELECT e.first_name, e.last_name, m.first_name, m.last_name,
       LENGTH(m.first_name) AS fn_len,
       LENGTH(m.last_name) AS ln_len
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

--i made research on what had to be done, and ended up using dump which gave the following result typ=1 (varchar2) len=1(one character): 32 which stands for space in ASCII code
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       NVL(m.first_name || ' ' || m.last_name, 'No manager') AS manager_name_nvl,
       DUMP(m.first_name || ' ' || m.last_name) AS dump_val
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id
WHERE m.employee_id IS NULL;

-- i then found out from research that i can use nullif(trim(), '') to convert the spaces into empty. which ended up working and replacing now null with 'no manager'
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(NULLIF(TRIM(m.first_name || ' ' || m.last_name), ''), 'No manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

C4
-- list of students with no enrollment at all.
select s.student_id 
from students s
join enrollments e on s.student_id=e.student_id
where e.enrollment_id is null
order by student_id;

C5
-- list every department along with the name of its manager, number of employees in it.
select d.department_name,
       nvl(nullif(trim(e.first_name || ' ' || e.last_name), ''), 'No manager') as manager_name,
       count(m.employee_id) AS employee_count
from departments d
left join employees e  on d.manager_id = e.employee_id
left join employees m on m.department = d.department_name
group by d.department_name, e.first_name, e.last_name
order by d.department_name;

D1
-- use subquerry to list names of students who enrolled in pl/sql programming.
select first_name, last_name
from students
where student_id in(
    select student_id
    from enrollments 
    where course_id=(select course_id from courses where course_code='CS202')
    );

D2
--using correlated subquery, list every course whose avg enrollment score is above the overall avg score across enrollments
select c.course_name
from courses c
where (
    select avg(e.score)
    from enrollments e
    where e.course_id=c.course_id) > (select avg(score) from enrollments);
    
D3
--using correlated, find employee's with the highest salry in their own department.
select e.first_name, e.last_name, e.salary, e.department
from employees e
where e.salary=(
    select max(salary) 
    from employees s
    where s.department=e.department)
order by e.salary desc;

D4
--list the names of courses that have never had a sinle enrollment using in.
select course_name
from courses 
where course_id not in(
    select course_id
    from enrollments);

E1
--add a new column advisor_id number to the students table, referencing employees(employee_id).
alter table students
add (advisor_id number references employees(employee_id));

E2
-- every employee salry must be increases by 5%
update employees
set salary = salary + (salary*0.5)
where department = 'Engineering';
commit;

E3
--the select statement to confirm what rows will be affected (status=actuve, score<73 and grade=c)
select *
from enrollments
where status='Active' and grade='C' and score<73;
-- the delete statement to remove the rows in enrollment where status=active, score<73 and grade=c.
delete from enrollments
where status='Active' and grade='C' and score<73;
commit;

E4
-- create a view called honor_roll showing full name, gpa>=3.7, enrollment date of every student with gpa of 3.7 or above ordered by gpa desc
create view honor_roll as
    select first_name|| ' ' ||last_name as full_name, gpa, enrollment_date
    from students
    where gpa>=3.7
    order by gpa desc;
--single select * from honor_roll query used for checking it.
select * from honor_roll;

F1
-- using rank() function to rank students by gpa within their own enrollment cohort, showing student name, enrollment date and rank.
select first_name|| ' ' ||last_name as full_name, enrollment_date, gpa, 
rank() over (partition by enrollment_date order by gpa desc) as gpa_rank
from students
order by enrollment_date, gpa_rank;


