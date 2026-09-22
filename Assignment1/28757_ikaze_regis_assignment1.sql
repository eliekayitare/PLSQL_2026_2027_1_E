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