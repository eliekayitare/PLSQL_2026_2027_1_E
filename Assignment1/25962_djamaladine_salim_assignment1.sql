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
