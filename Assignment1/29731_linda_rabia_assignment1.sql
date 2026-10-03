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