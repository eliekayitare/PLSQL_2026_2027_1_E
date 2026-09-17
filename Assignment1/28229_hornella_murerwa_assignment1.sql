-- ============================================================
-- Assignment 1: SQL Mastery
-- Student: Hornella Murerwa
-- Student ID: 28229
-- Branch: 28229_hornella_murerwa_assignment1
-- Database: XEPDB1, lecturer user
-- ============================================================


-- ============ Section A: Filtering, Sorting, Expressions ============

-- A1 (3 pts): Students with GPA >= 3.5, highest GPA first.
-- WHERE filters rows where GPA is high enough; ORDER BY DESC sorts
-- highest GPA at the top. Only the requested columns are selected.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2 (3 pts): 4-credit courses in the Computer Science department.
-- Two conditions combined with AND. Only the requested columns shown.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3 (4 pts): Categorize students into Honors / Good / Probation using CASE.
-- CASE evaluates WHEN clauses top-down, so the highest bracket is tested first.
SELECT first_name, last_name,
  CASE
    WHEN gpa >= 3.7                 THEN 'Honors'
    WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;


-- A4 (5 pts): Students with @email.com emails enrolled on/after 1-JAN-2024.
-- LIKE '%@email.com' anchors the domain at the end of the email string.
-- DATE '2024-01-01' is Oracle's ANSI date literal for a fixed date.
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;