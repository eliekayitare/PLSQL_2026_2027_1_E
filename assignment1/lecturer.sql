--SECTION A: Filtering, Sorting, and Expressions

-- A1: Display the first name, last name, and email of students
-- whose GPA is 3.5 or higher.
-- The WHERE clause filters students by GPA.
-- The ORDER BY clause sorts the results from highest GPA to lowest GPA.

select first_name,last_name,email from students where gpa>=3.5 order by gpa desc;


-- A2:Retrieve the course name, course code, and instructor
-- from the COURSES table.
-- The WHERE clause filters courses that belong to the
-- 'Computer Science' department and have 4 credits.


select course_name,course_code,instructor from courses where department='Computer Science' and credits=4;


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

--SECTION B:  Aggregation and Grouping

-- B1:AVG() calculates the average salary for employees in each department.
-- ROUND(..., 2) rounds the average salary to 2 decimal places.
-- GROUP BY department creates one result for each department.
-- ORDER BY average_salary DESC sorts the results from the
-- highest average salary to the lowest average salary.


select department,round(avg(salary),2) as average_salary
from employees group by department order by average_salary desc;
 
-- B2: Display each course name and the number of students enrolled
-- in that course.
-- The LEFT JOIN ensures that courses with zero enrollments are also included.
-- COUNT(e.course_id) counts the enrollment records for each course.
-- GROUP BY creates one result for each course.
-- ORDER BY sorts the courses from the highest enrollment count
-- to the lowest enrollment count.

select 
c.course_name,count(e.course_id)as enrollment_count from courses c left join enrollments e on c.course_id = e.course_id
group by c.course_name order by enrollment_count desc;


--B3--The JOIN connects the COURSES table with the ENROLLMENTS table
-- using course_id.
-- COUNT() counts the number of enrollments for each course.
-- GROUP BY creates one group for each course.
-- HAVING filters the grouped results and keeps only courses
-- with more than 5 enrollments.

SELECT
    c.course_name,COUNT(e.course_id) AS enrollment_count FROM courses c JOIN enrollments e ON c.course_id = e.course_id
    GROUP BY c.course_name HAVING COUNT(e.course_id) > 5;

-- B4--The JOIN connects the STUDENTS table with the ENROLLMENTS table
-- using student_id.
-- AVG() calculates the average score for each student and ignores and NULL scores automatically.
-- ROUND() rounds the average score to 1 decimal place.
-- GROUP BY creates one result for each student.
-- HAVING ensures that only students with at least one non-NULL and score are included.


select
  s.first_name || '  ' || s.last_name as full_name, round(avg(e.score),1) as average_score from students s join enrollments e
  on s.student_id = e.student_id group by s.first_name,s.last_name having count(e.score)>0;


--B5-- for all students in the STUDENTS table.
-- MAX() returns the highest GPA.
-- MIN() returns the lowest GPA.
-- AVG() calculates the average GPA.

SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


  






    
    
  

    
    
    
    
    
    


    
    
        
        
        







    
    
    
    


 

    


   



   

   





