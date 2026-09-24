-- A1
-- List the first name, last name, and email of students
-- whose GPA is 3.5 or higher, ordered from highest to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2
-- List Computer Science courses that carry 4 credits,
-- showing the course name, course code, and instructor.

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;


-- A3
-- Use CASE to classify each student according to GPA:
-- Honors for GPA 3.7 or higher, Good for GPA from 3.0 to 3.69,
-- and Probation for GPA below 3.0.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4
-- List students whose email domain is email.com and whose
-- enrollment date is on or after January 1, 2024.
-- Show the student's name and enrollment date in ascending order.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- B1
-- Calculate the average salary for each department,
-- rounded to two decimal places, and order departments
-- from the highest average salary to the lowest.

SELECT department, 
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


-- B2
-- Count the number of enrollments for each course,
-- including courses that have zero enrollments.
-- Order the courses by enrollment count from highest to lowest.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3
-- Use HAVING to show only courses that have more than
-- five enrollments, ordered by enrollment count descending.

SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.course_id) > 5
ORDER BY enrollment_count DESC;


-- B4
-- Calculate the average score for each student who has
-- at least one enrollment with a non-NULL score.
-- Round the average score to one decimal place.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name
ORDER BY student_name;


-- B5
-- Find the highest GPA, lowest GPA, and average GPA
-- for all students in a single query.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- C1
-- List every enrollment with the student's full name,
-- course name, and grade using inner joins between
-- STUDENTS, ENROLLMENTS, and COURSES.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;


-- C2
-- List every course together with the budget of the department
-- that offers the course. A LEFT JOIN keeps courses even when
-- no matching department budget is found.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


-- C3
-- Use a self-join on EMPLOYEES to display each employee
-- together with the name of their manager. Employees without
-- a manager are displayed as 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN e.manager_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


-- C4
-- Use a LEFT JOIN to find students who do not have
-- any enrollment records.

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5
-- List every department with the name of its manager and
-- the number of employees belonging to that department.
-- LEFT JOINs ensure that departments are included even when
-- matching employee records are missing.

SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.manager_id = e.employee_id
LEFT JOIN employees emp
    ON d.department_name = emp.department
GROUP BY d.department_name, e.first_name, e.last_name
ORDER BY d.department_name;


-- D1
-- Use subqueries to find the names of students who are enrolled
-- in the course with course code CS202 (PL/SQL Programming).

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


-- D2
-- Use a correlated subquery to find courses whose average
-- enrollment score is greater than the overall average score
-- across all enrollments.

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);


-- D3
-- Use a correlated subquery to find employees whose salary
-- is equal to the highest salary within their own department.

SELECT first_name || ' ' || last_name AS employee_name,
       department,
       salary
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);


-- D4
-- Use IN with a subquery to find courses that have never
-- appeared in the ENROLLMENTS table.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


-- E1
-- Add an advisor_id column to STUDENTS and create a foreign-key
-- constraint so that advisor_id references employee_id in EMPLOYEES.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2
-- Increase the salary of every employee in the Engineering
-- department by 5 percent.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3 SELECT
-- First select the enrollments that meet the DELETE conditions
-- to verify which rows will be affected before deleting them.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E3 DELETE
-- Delete enrollments whose status is Active, grade is C,
-- and score is below 73.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4
-- Create the HONOR_ROLL view containing the full name, GPA,
-- and enrollment date of students with a GPA of 3.7 or above.
-- Then select all records from the view to verify it.

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;


-- F1
-- Use the RANK window function to rank students by GPA
-- within each enrollment-date cohort.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;