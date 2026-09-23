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




        