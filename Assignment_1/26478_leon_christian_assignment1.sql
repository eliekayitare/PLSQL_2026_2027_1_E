-- A1: List the first name, last name, and email of all students with a GPA of 3.5 or higher, 
-- ordered from highest to lowest GPA.
-- Explanation: We use SELECT to specify the exact columns needed (first_name, last_name, email). 
-- The WHERE clause filters the records to only include students where the gpa is >= 3.5. 
-- The ORDER BY clause sorts the final results in descending order (DESC) based on the gpa column.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List all courses in the "Computer Science" department that carry 4 credits, 
-- showing course name, course code, and instructor.
-- Explanation: We use SELECT to retrieve the course_name, course_code, and instructor columns. 
-- The WHERE clause filters the results to only include rows where the department is exactly 
-- 'Computer Science' AND the credits equal 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: Using CASE, produce a report of every student's name and a new column standing 
-- that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 3.0 and 3.69, 
-- and 'Probation' for anything below 3.0.
-- Explanation: We use the CASE statement to evaluate the gpa column for each student. 
-- The WHEN clauses check the specific GPA ranges and return the corresponding text string. 
-- The ELSE clause catches any GPA below 3.0 and assigns 'Probation'. 
-- We alias the result of the CASE expression as 'standing'.
SELECT first_name, 
       last_name,
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, 
-- showing name and enrollment date, sorted by enrollment date.
-- Explanation: We use the LIKE operator with '%@email.com' to filter for the specific email domain. 
-- We use a date condition (enrollment_date >= DATE '2024-01-01') to filter students who enrolled 
-- on or after January 1st, 2024. Finally, we select the required columns and order the results 
-- by the enrollment_date.
SELECT first_name, 
       last_name, 
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;