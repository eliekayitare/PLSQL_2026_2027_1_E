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
