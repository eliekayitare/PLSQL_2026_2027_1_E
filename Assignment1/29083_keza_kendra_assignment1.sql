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
