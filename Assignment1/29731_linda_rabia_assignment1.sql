-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: Linda Rabia (29731)
-- Branch: 29731_linda_rabia_assignment1
-- Database: Oracle 21c XE, PDB: linda, Schema: lecturer
-- =====================================================================




-- =====================================================================
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
-- =====================================================================

-- A1. List the first name, last name, and email of all students 
-- with a GPA of 3.5 or higher, ordered from highest to lowest GPA.

-- Uses WHERE for filtering on GPA and ORDER BY DESC for sorting.

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2. List all courses in the "Computer Science" department 
-- that carry 4 credits, showing course name, course code, and instructor.

-- Two filter conditions combined with AND.

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3. Using CASE, produce a report of every student's name and 
-- a new column standing that shows 'Honors' for GPA >= 3.7, 'Good' for 
-- GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0.

-- CASE expression creates the derived column; NULL GPA is handled 
-- by falling into the ELSE branch.

SELECT first_name || ' ' || last_name AS student_name,
CASE
 WHEN gpa >= 3.7 THEN 'Honors'
 WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
 ELSE 'Probation'
END AS standing
FROM students;

-- A4. List all students whose email domain is email.com and who 
-- enrolled on or after 1-JAN-2024, showing name and enrollment date, 
-- sorted by enrollment date.

-- LIKE with '%@email.com' matches the domain; DATE literal ensures correct 
-- comparison with the DATE column.

SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
 AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;






-- =====================================================================
-- SECTION B: GROUP FUNCTIONS AND AGGREGATION
-- =====================================================================

-- B1. For each department, show the department name and the 
-- average salary of its employees, rounded to 2 decimal places. 

-- Order by average salary descending.

SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2. Show each course's course name and how many students are 
-- enrolled in it, including courses with zero enrollments. 

-- Order by enrollment count descending.

SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3. Using HAVING, list only the courses that have more than 5 enrollments.

SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4. For each student, show their full name and their average 
-- score across all their enrollments, but only include students who have 
-- at least one enrollment with a non-NULL score.

SELECT s.first_name || ' ' || s.last_name AS student_name, ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0
ORDER BY avg_score DESC;

-- B5. Find the highest, lowest and average GPA across all 
-- students in a single query, each in its own labeled column.

SELECT MAX(gpa) AS highest_gpa,
 MIN(gpa) AS lowest_gpa,
 ROUND(AVG(gpa), 2) AS average_gpa
FROM students;





-- ======================
-- SECTION C: JOINS
-- ======================

-- C1. List each enrollment as: student full name, course name, 
-- and grade.

-- Inner join across three tables.

SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2. List every course with its department's budget. Include 
-- courses with no matching department.

SELECT c.course_name, c.department, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3. Self-join on EMPLOYEES. Show 'No Manager' instead of NULL.

SELECT e.first_name || ' ' || e.last_name AS employee_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4. List all students with no enrollments at all (JOIN, not subquery).

SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5. Every department with its manager's name and employee count.

SELECT d.department_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name, (SELECT COUNT(*)
FROM employees e
WHERE e.department = d.department_name) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id;


-- ===========================
-- SECTION D: SUBQUERIES
-- ===========================

-- D1. Using a subquery (not a join), list students enrolled in 
-- "PL/SQL Programming" (course code CS202).

SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
 SELECT e.student_id
 FROM enrollments e
 JOIN courses c ON e.course_id = c.course_id
 WHERE  c.course_code = 'CS202'
);

-- D2. Using a correlated subquery, list every course whose average 
-- enrollment score is above the overall average score.

SELECT c.course_name, ROUND((SELECT AVG(e1.score)
FROM enrollments e1
WHERE e1.course_id = c.course_id), 2) AS course_avg_score
FROM courses c
WHERE (SELECT AVG(e1.score)
       FROM enrollments e1
       WHERE e1.course_id = c.course_id)
       >
       (SELECT AVG(e2.score)
        FROM enrollments e2);

-- D3. Find the employee(s) with the highest salary in their own 
-- department, using a correlated subquery.

SELECT e.first_name || ' ' || e.last_name AS employee_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
         SELECT MAX(e2.salary)
         FROM employees e2
         WHERE e2.department = e.department
         );

-- D4. Using IN with a subquery, list courses that have never had 
-- a single enrollment.

SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT DISTINCT course_id
                        FROM   enrollments
                        WHERE  course_id IS NOT NULL );
                        
                        
                        
                        
                        
                        
                        
                        
                        
                        
-- =============================================
-- SECTION E: DATA DEFINITION & MANIPULATION
-- =============================================

-- E1. Add advisor_id NUMBER to STUDENTS, referencing employees.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);

-- E2. Raise salary of every "Engineering" employee by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3. DELETE enrollments with status = 'Active', grade = 'C', 
-- and score < 73. Show the SELECT first, then the DELETE.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4. Create view honor_roll and check it with SELECT *.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;


-- =======================
-- SECTION F: BONUS
-- ========================

-- F1. Using RANK(), rank students by GPA within  their enrollment 
-- cohort (partition by enrollment_date).

SELECT first_name || ' ' || last_name AS student_name, enrollment_date, gpa, RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;