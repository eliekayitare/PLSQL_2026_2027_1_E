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



-- ============ Section B: Aggregation & Grouping ============

-- B1 (4 pts): Average salary per department, rounded to 2 decimals,
-- ordered highest average first. JOIN matches employees to their
-- department by name (both tables store the department as VARCHAR2).
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


-- B2 (4 pts): Enrollment count per course, including zero-enrollment
-- courses. LEFT JOIN keeps every course; COUNT(en.enrollment_id)
-- returns 0 for courses with no rows in ENROLLMENTS.
SELECT c.course_name,
       COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3 (4 pts): Courses with more than 5 enrollments. HAVING is required
-- because we filter on an aggregate (COUNT); WHERE cannot do this.
SELECT c.course_name,
       COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5;


-- B4 (4 pts): Average score per student, only students with at least
-- one non-NULL score. AVG ignores NULLs; HAVING COUNT(score) >= 1
-- filters out students whose scores are all NULL. Full name built
-- with || string concatenation. Rounded to 1 decimal.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(en.score), 1) AS avg_score
FROM students s
JOIN enrollments en ON en.student_id = s.student_id
GROUP BY s.first_name, s.last_name
HAVING COUNT(en.score) >= 1;


-- B5 (4 pts): Highest, lowest, and average GPA across all students,
-- each in its own aliased column. No GROUP BY needed — aggregates
-- over the whole table.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;