-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: Jarwin Monboe (26233)
-- Branch: 26233_jarwin_monboe_assignment1
-- =====================================================================

-- =====================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- =====================================================================

-- List first name, last name, and email of students with GPA >= 3.5,
-- ordered from highest to lowest GPA
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- List Computer Science courses with 4 credits, showing course name,
-- course code, and instructor
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- Use CASE to classify each student's standing based on GPA:
-- 'Honors' (>= 3.7), 'Good' (3.0-3.69), 'Probation' (< 3.0).
SELECT first_name, last_name, gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;

-- List students with an @email.com address who enrolled on or after
-- 1-JAN-2024, sorted by enrollment date. Uses STUDENTS.enrollment_date,
-- not ENROLLMENTS.
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- =====================================================================
-- SECTION B: Aggregation and Grouping
-- =====================================================================

-- Average salary per department, rounded to 2 decimals, descending.
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- Enrollment count per course, including courses with zero enrollments.
-- LEFT JOIN preserves unmatched courses; COUNT(e.enrollment_id)
-- (not COUNT(*)) correctly returns 0 rather than 1 for unmatched rows.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- Courses with more than 5 enrollments, using HAVING.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- Average score per student, only for students with at least one
-- non-NULL score. AVG() ignores NULLs automatically.
SELECT s.first_name, s.last_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;

-- Highest, lowest, and average GPA across all students in one row.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- =====================================================================
-- SECTION C: Joins
-- =====================================================================

-- Student full name, course name, and grade for every enrollment,
-- using an inner join across ENROLLMENTS, STUDENTS, and COURSES.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- Every course with its department's budget, preserving courses even
-- if no matching department budget is found (LEFT JOIN).
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name
ORDER BY c.course_name;

-- Self-join on EMPLOYEES to show each employee next to their manager.
-- NOTE: an earlier attempt used NVL(m.first_name || ' ' || m.last_name,
-- 'No Manager'), but Oracle's || treats NULL as an empty string, so
-- NULL || ' ' || NULL evaluates to ' ' (a space), not NULL - meaning
-- NVL never fired. Fixed by checking m.employee_id IS NULL directly.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
         WHEN m.employee_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- Students with no enrollments at all, using a JOIN (anti-join pattern
-- via LEFT JOIN + IS NULL), not a subquery.
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- Each department with its manager's name and employee count.
-- Two LEFT JOINs to EMPLOYEES: one for the manager (1:1), one for
-- counting the number of employees in a department (GROUP BY/COUNT
-- after joining).
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;


-- =====================================================================
-- SECTION D: Subqueries
-- =====================================================================

-- Students enrolled in "PL/SQL Programming" (CS202), using nested
-- subqueries (not a join). course_code confirmed unique, so '=' is safe.
SELECT first_name, last_name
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

-- Courses whose average enrollment score exceeds the overall average
-- score, using a correlated subquery.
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

-- Employee(s) with the highest salary in their own department, using a
-- correlated subquery comparing against the department's MAX(salary).
SELECT e.first_name, e.last_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- Courses that have never had a single enrollment, using NOT IN with a
-- subquery. Verified enrollments.course_id has no NULL values, so
-- NOT IN is safe here despite its general fragility with NULLs.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


-- =====================================================================
-- SECTION E: Data Definition & Manipulation
-- =====================================================================

-- Add advisor_id column to STUDENTS, referencing EMPLOYEES.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- Raise salary of every employee in the "Engineering" department by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- Delete enrollments with status = 'Active', grade = 'C', and
-- score < 73.
-- Confirm which rows will be deleted
SELECT * FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- Actual delete
DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

COMMIT;

-- Create a view of students with GPA >= 3.7 ("honor roll"), ordered
-- by GPA descending. CREATE OR REPLACE used to avoid ORA-00955 on re-run.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;
