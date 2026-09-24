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

--SECTION C : joins

--C1-- the course name, and the grade.
-- The INNER JOIN connects STUDENTS to ENROLLMENTS using student_id
-- and connects ENROLLMENTS to COURSES using course_id.
-- The || operator combines the student's first name and last name
-- into one full name.
-- Only records that have matching data in all three tables are returned.

SELECT
    s.first_name || ' ' || s.last_name AS student_full_name,c.course_name,  e.grade FROM students s INNER JOIN enrollments e
     ON s.student_id = e.student_id INNER JOIN courses c  ON e.course_id = c.course_id;
  
  --C2-- department that offers the course.
-- The LEFT JOIN connects COURSES to DEPARTMENTS by matching
-- courses.department with departments.department_name.
-- LEFT JOIN ensures that every course is included, even when
-- there is no matching department.
-- If a course has no matching department, the budget will appear and as NULL.

SELECT
    c.course_name,d.budget AS department_budget FROM courses c LEFT JOIN departments d  ON c.department = d.department_name;
    
-- C3---The EMPLOYEES table is used twice: "e" represents the employee  and "m" represents the manager.
-- The LEFT JOIN ensures that employees who do not have a manager and are still included.
-- The NVL() function replaces NULL with 'No Manager' for employees and who do not have a manager.
-- The JOIN matches the employee's manager_id with the manager's employee_id.


SELECT
    e.first_name || ' ' || e.last_name AS employee_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
    FROM employees e LEFT JOIN employees m  ON e.manager_id = m.employee_id;
    
--C4--The LEFT JOIN connects STUDENTS with ENROLLMENTS using student_id.
-- LEFT JOIN keeps all students, including those without enrollments.
-- The WHERE clause checks for NULL in the ENROLLMENTS table.
-- A NULL enrollment means that the student has no enrollment record.

SELECT 
s.first_name, s.last_name, s.email FROM  students s LEFT JOIN enrollments e ON  s.student_id = e.student_id
WHERE e.student_id IS NULL;


--C5--The first LEFT JOIN connects DEPARTMENTS to EMPLOYEES
-- to retrieve the manager's name using manager_id.
-- The second LEFT JOIN connects DEPARTMENTS to EMPLOYEES
-- again to count employees whose department matches and department name.
-- COUNT() calculates the number of employees in each department.
-- GROUP BY ensures one row is returned per department.

SELECT
    d.department_name, m.first_name  || ' ' || m.last_name AS manager_name, COUNT(e.employee_id) AS employee_count
      FROM departments d LEFT JOIN employees m ON d.manager_id = m.employee_id
    LEFT JOIN employees e ON d.department_name = e.department GROUP BY d.department_name,m.first_name,m.last_name;
    
    --SECTION D:subqueries
    
    
--D1-- A subquery is used to find the course_id of course code CS202.
-- The main query then uses that course_id to find matching students
-- from the ENROLLMENTS table.
-- No JOIN is used, as required by the question.

SELECT
    first_name,last_name FROM students WHERE student_id IN (SELECT student_id FROM enrollments WHERE course_id = (
    SELECT course_id FROM courses WHERE course_code = 'CS202'));


--D2--is greater than the overall average score of all enrollments.
-- The correlated subquery calculates the average score for
-- the current course by referring to the outer course_id.
-- The second subquery calculates the overall average score and across all enrollments.
-- Only courses whose course average is greater than  and overall average are returned.

SELECT
    c.course_name FROM courses c WHERE (SELECT AVG(e.score)FROM enrollments e WHERE e.course_id = c.course_id)>
    (SELECT AVG(score) FROM enrollments);
    

--D3--The outer query selects each employee's name, salary, and department.
-- The correlated subquery finds the maximum salary for the same and department as the current employee.
-- The condition e.salary = the maximum department salary ensures
-- that only the highest-paid employee(s) in each department are returned.
-- If multiple employees have the same highest salary, all of them are shown.

SELECT
    e.first_name,e.last_name,e.salary,e.department FROM employees e WHERE e.salary = (SELECT MAX(e2.salary)
    FROM employees e2 WHERE e2.department = e.department);
    
    

--D4--NOT IN excludes those courses from the COURSES table.
-- Therefore, only courses with no enrollment records are returned.
-- The query uses IN/NOT IN with a subquery as required.

SELECT
    course_name FROM courses WHERE course_id NOT IN (SELECT course_id FROM enrollments);
    
    -- E1: Add a new column advisor_id to the STUDENTS table.
-- The advisor_id column stores the employee ID of a student's advisor.
-- A foreign key constraint is created to ensure that advisor_id
-- references a valid employee_id in the EMPLOYEES table.

ALTER TABLE students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_students_advisor
    FOREIGN KEY (advisor_id)
    REFERENCES employees(employee_id)
);


    
-- E2: Increase the salary of all employees in the Engineering department by 5%.
-- The SET clause updates the salary by multiplying the current salary by 1.05.
-- The WHERE clause ensures that only employees in the Engineering
-- department are affected.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: First, display the enrollments that will be deleted.
-- This query identifies enrollments with status 'Active',
-- grade 'C', and a score below 73.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
-- E3: Delete all enrollments with status 'Active',
-- grade 'C', and a score below 73.
-- Only rows matching all three conditions are removed.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
--E4.
    --create the view using standard CREATE VIEW syntax
    
        create view honor_roll as select first_name || ' ' || last_name as Full_name, gpa, enrollment_date
        from students where gpa >= 3.7 order by gpa desc;
    
    -- Verification of Created view honor_roll
        select * from honor_roll; 
        
        --SECTION F:BONUS 
        
-- F1--Each distinct enrollment_date is treated as a separate cohort.
-- RANK() assigns a GPA rank within each cohort.
-- PARTITION BY enrollment_date creates a separate ranking for each enrollment date.
-- ORDER BY gpa DESC ranks students from the highest GPA to the lowest GPA.

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students;


    
    
    
    







    
    
  

    
    
    
    
    
    


    
    
        
        
        







    
    
    
    


 

    


   



   

   





