-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student ID: 28801
-- Student: Obay Abbas
-- =====================================================================

-- A1: Students with GPA >= 3.5, ordered from highest to lowest GPA
SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC;











-- A2: Computer Science courses that carry 4 credits
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;












-- A3: CASE expression to create the new column "standing"
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       CASE
            WHEN gpa >= 3.7 THEN 'Honors'
            WHEN gpa >= 3.0 THEN 'Good'
            ELSE 'Probation'
       END AS standing
FROM   students;














-- A4: Students with email domain email.com enrolled on/after 1-JAN-2024
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM   students
WHERE  email LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;












-- B1: Average salary per department (rounded to 2 decimals), highest first
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC NULLS LAST;












-- B2: Number of enrollments per course, including courses with zero enrollments
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;












-- B3: Courses with more than 5 enrollments (HAVING filters after grouping)
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;












-- B4: Average score per student (only students with at least one non-NULL score)
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY avg_score DESC;











-- B5: Highest, lowest and average GPA in a single query
SELECT MAX(gpa)           AS highest_gpa,
       MIN(gpa)           AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM   students;











-- C1: Each enrollment with student name, course name and grade (INNER JOIN on 3 tables)
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM   enrollments e
INNER JOIN students s ON s.student_id = e.student_id
INNER JOIN courses  c ON c.course_id  = e.course_id;










-- C2: Every course with its department budget (LEFT JOIN keeps courses without a match)
SELECT c.course_name,
       c.department,
       d.budget
FROM   courses c
LEFT JOIN departments d ON d.department_name = c.department;










-- C3: Self-join on EMPLOYEES: employee name next to manager name
-- NVL2 checks if a manager exists (mgr.employee_id); if not, shows 'No Manager'
SELECT emp.first_name || ' ' || emp.last_name AS employee_name,
       NVL2(mgr.employee_id,
            mgr.first_name || ' ' || mgr.last_name,
            'No Manager') AS manager_name
FROM   employees emp
LEFT JOIN employees mgr ON mgr.employee_id = emp.manager_id;









-- C4: Students with no enrollments (LEFT JOIN + filter on the missing side)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM   students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.enrollment_id IS NULL;









-- C5: Each department with its manager name and number of employees
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(emp.employee_id)             AS employee_count
FROM   departments d
LEFT JOIN employees m   ON m.employee_id  = d.manager_id
LEFT JOIN employees emp ON emp.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;









-- D1: Students enrolled in "PL/SQL Programming" (CS202) using subqueries
SELECT first_name || ' ' || last_name AS student_name
FROM   students
WHERE  student_id IN (SELECT student_id
                      FROM   enrollments
                      WHERE  course_id = (SELECT course_id
                                          FROM   courses
                                          WHERE  course_code = 'CS202'));
                                          
                                          
                                          
                                          
                                          
                                          
                                          
                                          
                                          
  -- D2: Correlated subquery: courses whose average score is above the overall average
SELECT c.course_name
FROM   courses c
WHERE  (SELECT AVG(e.score)
        FROM   enrollments e
        WHERE  e.course_id = c.course_id)
       >
       (SELECT AVG(score) FROM enrollments);    
       
       
       
       
       
       
       
       
       
  -- D3: Employee(s) with the highest salary in their own department (correlated subquery)
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM   employees e
WHERE  e.salary = (SELECT MAX(e2.salary)
                   FROM   employees e2
                   WHERE  e2.department = e.department);   
                   
                   
                   
                   
                   
                   
                   
                   
                   
 -- D4: Courses that never had a single enrollment (IN / NOT IN with a subquery)
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (SELECT course_id
                         FROM   enrollments
                         WHERE  course_id IS NOT NULL);          
                         
                         
                         
                         
                         
                         
                         
                         
                         
 -- E1: Add advisor_id to STUDENTS as a foreign key to EMPLOYEES(employee_id)
ALTER TABLE students
ADD (advisor_id NUMBER,
     CONSTRAINT fk_students_advisor
        FOREIGN KEY (advisor_id) REFERENCES employees(employee_id));     
        
        
        
        
        
        
        
        
        
  -- E1 (verify): Check that the new column exists
DESC students;   









-- E2 (before): Engineering salaries before the update
SELECT employee_id, first_name, last_name, salary
FROM   employees
WHERE  department = 'Engineering';



-- E2: Raise salary of every employee in Engineering by 5%
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';




-- E2 (after): Engineering salaries after the update
SELECT employee_id, first_name, last_name, salary
FROM   employees
WHERE  department = 'Engineering';









-- E3 (step 1): SELECT to confirm which rows would be deleted
SELECT *
FROM   enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;









-- E3 (step 2): DELETE the same rows (same WHERE condition)
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;









-- E4: Create view honor_roll (students with GPA >= 3.7, highest GPA first)
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER BY gpa DESC;  









-- E4: Query used to check the view
SELECT * FROM honor_roll;









-- Save the changes made by E1-E4
COMMIT;









-- F1: Rank students by GPA within their enrollment cohort (same enrollment_date)
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM   students
ORDER BY enrollment_date, gpa_rank;


