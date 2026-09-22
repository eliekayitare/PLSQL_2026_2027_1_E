
--------------------------------------------------------------------------------
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1
-- Names:  Singizwa Benitha
--ID: 27908
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
--------------------------------------------------------------------------------
-- A1: List of names and email of students with GPA >= 3.5 in descending order of GPA.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2 : List of Computer Science courses with 4 credits, showing course name, course code, and instructor.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: List of students with their full name and academic standing based on GPA.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4:List of students with email.com domain enrolled from 2024
SELECT first_name,last_name,enrollment_date FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;





