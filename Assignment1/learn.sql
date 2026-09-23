--Section A — Filtering, Sorting & Expressions
--A1
-- A1: List students with GPA of 3.5 or higher,
-- showing their first name, last name, and email.
-- Results are ordered from highest GPA to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

--A2
-- A2: List 4-credit courses belonging to the Computer Science department.
-- Display the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  
  --A3
  -- A3: Classify every student according to GPA using CASE.
-- GPA >= 3.7 is Honors, 3.0–3.69 is Good,
-- and anything below 3.0 is Probation.

SELECT first_name || ' ' || last_name AS full_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

--A4
-- A4: Find students whose email belongs to email.com
-- and whose enrollment date is on or after 1-JAN-2024.
-- The enrollment_date is taken from STUDENTS as required.

SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- Section B: Aggregation and Grouping
-- B1: Calculate the average salary for each department.
-- ROUND is used to display the average salary to 2 decimal places.
-- Results are ordered from highest average salary to lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

--B2
-- B2: Count the number of students enrolled in every course.
-- LEFT JOIN is used so that courses with zero enrollments
-- are also included.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

--B3
-- B3: Show only courses that have more than 5 enrollments.
-- HAVING filters the grouped results after COUNT is calculated.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5;

--B4
-- B4: Calculate each student's average enrollment score.
-- Students must have at least one non-NULL score.
-- The average is rounded to 1 decimal place.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

--B5
-- B5: Calculate the highest, lowest, and average GPA
-- for all students in one query.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

        