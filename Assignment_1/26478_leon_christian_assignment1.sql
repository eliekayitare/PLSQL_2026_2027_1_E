-- ============================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ============================================================================

-- A1 (3 pts): List the first name, last name, and email of all students with 
-- a GPA of 3.5 or higher, ordered from highest to lowest GPA.
-- Explanation: SELECT specifies the required columns. WHERE filters for gpa >= 3.5. 
-- ORDER BY gpa DESC sorts the results in descending order to show the highest GPAs first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2 (3 pts): List all courses in the "Computer Science" department that carry 
-- 4 credits, showing course name, course code, and instructor.
-- Explanation: SELECT retrieves the three requested columns. The WHERE clause uses 
-- the AND operator to apply two strict filters: department must equal 'Computer Science' 
-- and credits must equal 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' 
  AND credits = 4;

-- A3 (4 pts): Using CASE, produce a report of every student's name and a new 
-- column 'standing' that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 
-- 3.0 and 3.69, and 'Probation' for anything below 3.0.
-- Explanation: The CASE statement evaluates the 'gpa' column row by row. 
-- The WHEN clauses check the specific ranges and return the corresponding string. 
-- The ELSE clause acts as a catch-all for any GPA below 3.0. The result is aliased as 'standing'.
SELECT first_name, 
       last_name,
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4 (5 pts): List all students whose email domain is email.com and who enrolled 
-- on or after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date.
-- Explanation: WHERE uses the LIKE operator with '%@email.com' to match the domain. 
-- It also uses a date literal (DATE '2024-01-01') to filter for enrollments on or after Jan 1, 2024. 
-- ORDER BY enrollment_date sorts the output chronologically.
SELECT first_name, 
       last_name, 
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;