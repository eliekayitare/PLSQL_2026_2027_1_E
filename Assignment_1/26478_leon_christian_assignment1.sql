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

-- ============================================================================
-- SECTION B: Aggregation and Grouping
-- ============================================================================

-- B1 (4 pts): For each department, show the department name and the average salary 
-- of its employees, rounded to 2 decimal places. Order by average salary descending.
-- Explanation: We use GROUP BY department to aggregate the salary data. 
-- ROUND(AVG(salary), 2) calculates the mean salary and rounds it to 2 decimal places. 
-- ORDER BY avg_salary DESC sorts the final output from the highest to the lowest average.
SELECT department, 
       ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2 (4 pts): Show each course's course name and how many students are enrolled in it 
-- (count of rows in ENROLLMENTS per course_id), including courses with zero enrollments. 
-- Order by enrollment count descending.
-- Explanation: We use a LEFT JOIN from COURSES to ENROLLMENTS. This ensures that ALL 
-- courses are returned, even if they have no matching records in the enrollments table. 
-- COUNT(e.enrollment_id) counts the actual enrollments (which will be 0 for unmatched courses). 
-- We group by course_name and order by the count descending.
SELECT c.course_name, 
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
ORDER BY enrollment_count DESC;

-- B3 (4 pts): Using HAVING, list only the courses that have more than 5 enrollments.
-- Explanation: We JOIN courses and enrollments and group by the course. 
-- Unlike WHERE (which filters rows before grouping), the HAVING clause filters the 
-- aggregated groups, ensuring we only see courses where the COUNT of enrollments is > 5.
SELECT c.course_name, 
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4 (4 pts): For each student, show their full name and their average score across 
-- all their enrollments, but only include students who have at least one enrollment 
-- with a non-NULL score. Round the average to 1 decimal place.
-- Explanation: We JOIN students and enrollments. The WHERE clause filters out any 
-- enrollment records where the score is NULL. We then GROUP BY the student's ID and name, 
-- and use ROUND(AVG(e.score), 1) to calculate and format the average score.
SELECT s.first_name, 
       s.last_name, 
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5 (4 pts): Find the highest, lowest, and average GPA across all students in a single 
-- query, each in its own labeled column.
-- Explanation: By using aggregate functions (MAX, MIN, AVG) without a GROUP BY clause, 
-- the database calculates these statistics across the entire students table as a single row. 
-- ROUND is applied to the average for cleaner output.
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;