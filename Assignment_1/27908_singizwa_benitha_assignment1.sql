
--------------------------------------------------------------------------------
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1
-- Names:  Singizwa Benitha
--ID: 27908
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
--------------------------------------------------------------------------------
-- A1: List of names and email of students with GPA >= 3.5 in descending order of GPA.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2 : List of Computer Science courses with 4 credits, showing course name, course code, and instructor.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: List of students with their full name and academic standing based on GPA.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4:List of students with email.com domain enrolled from 2024
SELECT first_name,last_name,enrollment_date FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

----------------------------------------------------------------------------------------
-- SECTION B: AGGREGATION AND GROUPING
--------------------------------------------------------
-- B1 : Average salary per department, rounded to 2 decimals arranged in descending order of average salary.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Number of students enrolled in each course
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than 5 enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Average enrollment score for each student
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;

-- B5 : Highest, lowest, and average GPA across all students in one query.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

--------------------------------------------------------
-- SECTION C: JOINS
--------------------------------------------------------
--C1: List of students with their enrolled courses and instructors.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

--C2: List of courses with their department budget.
SELECT c.course_name, d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;
--C3: List of employees with their managers' names, showing 'No Manager' for employees without a manager.
SELECT 
    e.first_name || ' ' || e.last_name AS employee_name, 
    CASE 
        WHEN e.manager_id IS NULL THEN 'No Manager'
        ELSE m.first_name || ' ' || m.last_name 
    END AS manager_name 
FROM employees e 
LEFT JOIN employees m ON e.manager_id = m.employee_id;
---C4: List of students who are not enrolled in any courses.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
---C5: List of departments with their managers and the number of employees in each department.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       (SELECT COUNT(*) FROM employees e2 WHERE e2.department = d.department_name) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id;

--------------------------------------------------------
-- SECTION D: SUBQUERIES
--------------------------------------------------------
--- D1: List of students enrolled in the course with course code 'CS202'.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    JOIN courses c ON e.course_id = c.course_id
    WHERE c.course_code = 'CS202'
);
--D2: List of courses with average enrollment score above the overall average score across all courses.
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id)
      > (SELECT AVG(score) FROM enrollments);
--- D3: List of employees with the highest salary in their respective departments.
SELECT first_name || ' ' || last_name AS employee_name, department, salary
FROM employees e1
WHERE salary = (SELECT MAX(salary) FROM employees e2 WHERE e2.department = e1.department);
--- D4: List of courses that have no enrollments.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id FROM enrollments WHERE course_id IS NOT NULL
);
-------------------------------------------------------
-- SECTION E: DATA DEFINITION & MANIPULATION
--------------------------------------------------------
--E1: Add a new column 'advisor_id' to the 'students' table, which references the 'employee_id' in the 'employees' table.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);
---E2:  Raise the salary of every Engineering employee by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
-- E3: SELECT to confirm which rows would be deleted.
SELECT * FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3: DELETE all enrollments with status 'Active', grade 'C', score < 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: View of every student with GPA >= 3.7, ordered by GPA descending.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Check the view.
SELECT * FROM honor_roll;
----------------------------------------------------------------
-- SECTION F: BONUS
----------------------------------------------------------------

--- F1: List of students with their enrollment date, GPA, and rank based on GPA within the same enrollment date.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;

