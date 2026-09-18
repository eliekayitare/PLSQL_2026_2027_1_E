-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery 
-- Name: Djamaladine Salim
-- ID: 25962
-- ============================================================


-- ============================================================
-- SECTION A 
-- ============================================================

-- A1:
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2:
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4
ORDER BY course_code;


-- A3:
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students
ORDER BY gpa DESC;


-- A4:
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ============================================================
-- SECTION B 
-- ============================================================

-- B1: 
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC NULLS LAST;


-- B2: 
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3: 
SELECT c.course_name,
       COUNT(*) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(*) > 5
ORDER BY enrollment_count DESC;


-- B4: 
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY avg_score DESC;


-- B5: highest, lowest and average GPA in one row.
-- No GROUP BY, so the whole table is one group -> one row back.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================
-- SECTION C 
-- ============================================================

-- C1: 
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
JOIN courses c ON c.course_id = e.course_id
ORDER BY student_name, c.course_name;


-- C2: 
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department
ORDER BY c.department, c.course_name;


-- C3: 
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id
ORDER BY employee_name;


-- C4: 
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE e.enrollment_id IS NULL
ORDER BY s.student_id;


-- C5: 
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON m.employee_id = d.manager_id
LEFT JOIN employees emp ON emp.department = d.department_name
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name
ORDER BY employee_count DESC;

-- ============================================================
-- SECTION D 
-- ============================================================
 
-- D1: 

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
WHERE s.student_id IN (
    SELECT e.student_id
    FROM enrollments e
    WHERE e.course_id = (
        SELECT c.course_id
        FROM courses c
        WHERE c.course_code = 'CS202'
    )
)
ORDER BY student_name;
 
 
-- D2: 
SELECT c.course_name,
       c.course_code,
       ROUND((SELECT AVG(e.score)
              FROM enrollments e
              WHERE e.course_id = c.course_id), 2) AS course_avg_score
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id)
    > (SELECT AVG(e2.score) FROM enrollments e2)
ORDER BY course_avg_score DESC;
 
 
-- D3: 
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.salary DESC;
 
 
-- D4:
SELECT c.course_name,
       c.course_code
FROM courses c
WHERE c.course_id NOT IN (
    SELECT e.course_id
    FROM enrollments e
    WHERE e.course_id IS NOT NULL
)
ORDER BY c.course_code;
 
 
-- ============================================================
-- SECTION E 
-- ============================================================
 
-- E1: 
ALTER TABLE students
ADD (advisor_id NUMBER REFERENCES employees(employee_id));
 
 
-- E2: 

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
 
 
-- E3: 

SELECT enrollment_id, student_id, course_id, grade, score, status
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
 
 
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
 
 
-- E4: 
CREATE OR REPLACE VIEW honor_roll AS
SELECT s.first_name || ' ' || s.last_name AS full_name,
       s.gpa,
       s.enrollment_date
FROM students s
WHERE s.gpa >= 3.7
ORDER BY s.gpa DESC;
 
SELECT * FROM honor_roll;
 
 
-- ============================================================
-- SECTION F - 
-- ============================================================
 
SELECT s.first_name || ' ' || s.last_name AS student_name,
       s.enrollment_date AS cohort_date,
       s.gpa,
       RANK() OVER (PARTITION BY s.enrollment_date
                    ORDER BY s.gpa DESC) AS gpa_rank
FROM students s
ORDER BY s.enrollment_date, gpa_rank;
 