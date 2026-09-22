
-- A1: Display the first name, last name, and email of students
-- whose GPA is 3.5 or higher.
-- The WHERE clause filters students by GPA.
-- The ORDER BY clause sorts the results from highest GPA to lowest GPA.

select first_name,last_name,email from 
students where gpa>=3.5 order by gpa desc;

-- A2:Retrieve the course name, course code, and instructor
-- from the COURSES table.
-- The WHERE clause filters courses that belong to the
-- 'Computer Science' department and have 4 credits.


select course_name,course_code,instructor
from courses where department='Computer Science' 
and credits=4;

-- A3:-- Retrieve the course name, course code, and instructor
-- from the COURSES table.
-- The WHERE clause filters courses that belong to the
-- 'Computer Science' department and have 4 credits
SELECT first_name, last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
-- A3: Display the first name, last name, and enrollment date of students
-- whose email address ends with 'email.com' and who enrolled on or
-- after January 1, 2024 and The LIKE operator is used to match the email domain.
-- The >= operator filters students enrolled from January 1, 2024 onward.
-- The ORDER BY clause sorts the results by enrollment date
-- from the earliest date to the latest date.

SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

