--Section A — Filtering, Sorting & Expressions
--A1
-- A1: List students with GPA of 3.5 or higher,
-- showing their first name, last name, and email.
-- Results are ordered from highest GPA to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

--A2
-- A2: List 4-credit courses belonging to the Computer Science department.
-- Display the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  
  --A3
  -- A3: Classify every student according to GPA using CASE.
-- GPA >= 3.7 is Honors, 3.0–3.69 is Good,
-- and anything below 3.0 is Probation.

SELECT first_name || ' ' || last_name AS full_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

--A4
-- A4: Find students whose email belongs to email.com
-- and whose enrollment date is on or after 1-JAN-2024.
-- The enrollment_date is taken from STUDENTS as required.

SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- Section B: Aggregation and Grouping
-- B1: Calculate the average salary for each department.
-- ROUND is used to display the average salary to 2 decimal places.
-- Results are ordered from highest average salary to lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

--B2
-- B2: Count the number of students enrolled in every course.
-- LEFT JOIN is used so that courses with zero enrollments
-- are also included.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

--B3
-- B3: Show only courses that have more than 5 enrollments.
-- HAVING filters the grouped results after COUNT is calculated.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5;

--B4
-- B4: Calculate each student's average enrollment score.
-- Students must have at least one non-NULL score.
-- The average is rounded to 1 decimal place.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

--B5
-- B5: Calculate the highest, lowest, and average GPA
-- for all students in one query.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

--Section C: Joins
--C1
-- C1: List every enrollment with the student's full name,
-- the course name, and the grade.
-- An INNER JOIN is used across STUDENTS, ENROLLMENTS, and COURSES.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;
    
--C2
-- C2: Display every course together with the budget
-- of the department offering the course.
-- LEFT JOIN ensures courses without a matching department
-- are still displayed.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;
        
--C3
-- C3: Use a self-join on EMPLOYEES to display
-- each employee together with their manager.
-- Employees without managers are displayed as 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;
       
--C4
-- C4: Find students who have no enrollments.
-- LEFT JOIN is used and rows with no matching enrollment
-- are identified by NULL on the enrollment side.

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

--C5
-- C5: Display every department, its manager's name,
-- and the number of employees in that department.
-- LEFT JOIN ensures departments with zero employees are included.

SELECT d.department_name,
       NVL(e_manager.first_name || ' ' || e_manager.last_name,
           'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e_manager
       ON d.manager_id = e_manager.employee_id
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name,
         e_manager.first_name,
         e_manager.last_name;
         
         
--Section D: Subqueries       
--D1
-- D1: Find students enrolled in PL/SQL Programming (CS202).
-- A subquery first obtains the course_id for CS202.

SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
);

--D2
-- D2: Find courses whose average enrollment score
-- is higher than the overall average score.
-- The inner correlated subquery calculates the average score
-- for the current course.

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
);

--D3
-- D3: Find employees who have the highest salary
-- within their own department.
-- The correlated subquery finds the maximum salary
-- for the employee's department.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.salary,
       e.department
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

--D4
-- D4: Find courses that have never had an enrollment.
-- IN with a subquery is used as required by the assignment.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);  

--Section E: Data Definition & Manipulation
--E1
-- E1: Add advisor_id to STUDENTS and create a foreign-key
-- relationship to EMPLOYEES(employee_id).

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

--E2
-- E2: Increase the salary of every employee
-- in the Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

--E3
-- E3: Preview the enrollments that will be deleted.
-- These rows must have Active status, grade C,
-- and a score below 73.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
--Query for deleting them
-- E3: Delete the Active enrollments with grade C
-- and a score below 73.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
--E4
-- E4: Create the HONOR_ROLL view containing students
-- with GPA of 3.7 or above.
-- The result is ordered by GPA from highest to lowest.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


--Section F: Bonus
--F1
-- F1: Rank students by GPA within each enrollment-date cohort.
-- Each distinct enrollment_date forms a separate cohort.
-- RANK() gives students with the same GPA the same rank.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;

        