-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Student ID: 28036
-- Student Name: Isimbi Kabera Ghislaine
-- Assignment 1 
-- ============================================================

-- A1: Display students with GPA of 3.5 or higher,
SELECT first_name,last_name,email FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
-- A2: Computer Science courses with 4 credits
SELECT course_name,course_code,instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  -- A3: Student academic standing based on GPA
SELECT first_name,last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
-- A4: Students with email.com domain enrolled from 2024
SELECT first_name,last_name,enrollment_date FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
