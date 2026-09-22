-- A1) List of students with GPA >= 3.5, showing first name, last name, email only, in descending order of their GPA.

select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;





-- A3: Classify every student by GPA standing into Honors (>=3.7), Good (3.0-3.69), Probation (<3.0)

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





-- A2) List of Computer Science courses with 4 credits while showing course name, code, and instructor.

select course_name, course_code, instructor
from   courses
where  department = 'Computer Science'
and    credits = 4;