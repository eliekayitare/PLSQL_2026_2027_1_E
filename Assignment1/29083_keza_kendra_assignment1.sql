-- ===========================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1 : SQL Mastery
-- Author       : Keza Uluat Kendra | ID: 29083
-- Schema       : lecturer @ XEPDB1
-- ===========================================

-- ===========================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ===========================================

-- A1: WHERE keeps students with GPA >= 3.5; ORDER BY gpa DESC lists the highest GPA first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: two conditions joined with AND - the department must be 'Computer Science' and credits must be 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: CASE checks the GPA from the top band down and returns the first label that matches;
--     the full name is built with the || concatenation operator.
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       CASE
         WHEN gpa >= 3.7 THEN 'Honors'
         WHEN gpa >= 3.0 THEN 'Good'
         ELSE 'Probation'
       END AS standing
FROM students
ORDER BY gpa DESC;

-- A4: LIKE '%@email.com' matches every e-mail that ends with the domain email.com;
--     DATE '2024-01-01' is an ANSI date literal, so the filter does not depend on NLS settings.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ===========================================
-- SECTION B: Aggregation and Grouping
-- ===========================================

-- B1: departments are joined to employees on the department name; AVG gives the mean salary per
--     department and ROUND(..., 2) keeps two decimals. ORDER BY uses the alias.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2: LEFT JOIN keeps courses that have no enrollment; COUNT(e.enrollment_id) counts only real
--     enrollment rows, so a course with none shows 0 instead of 1.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: GROUP BY makes one group per course; HAVING filters the groups after counting,
--     keeping only courses with more than 5 enrollments.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: WHERE e.score IS NOT NULL removes ungraded enrollments before grouping, so only students
--     with at least one score appear; AVG is rounded to 1 decimal place.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: three aggregate functions over the whole table in one query; with no GROUP BY the result
--     is a single row with three labelled columns.
SELECT MAX(gpa)           AS highest_gpa,
       MIN(gpa)           AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ===========================================
