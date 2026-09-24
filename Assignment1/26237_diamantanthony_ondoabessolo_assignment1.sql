
-- Names: ONDO ABESSOLO Diamant Anthony
-- ID: 26237



-- ================ Assignment1 ================

-- Section A: Filtering, Sorting, and Expressions

-- ===================================
-- Question A1
-- Students with GPA of 3.5 or higher.
-- I used >= because the task says "3.5 or higher".
-- Selected only the three columns asked for. GPA is used in
-- ORDER BY but not displayed, because ORDER BY is evaluated
-- after the SELECT list.
-- ===================================
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- ===================================
-- Question A2
-- Computer Science courses worth 4 credits.
-- I combined two conditions with AND: department must match
-- 'Computer Science' exactly, and credits must equal 4.
-- Returns only the three columns the task specifies.
-- ===================================
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- ===================================
-- Question A3
-- Student GPA Academic Standing Report.
-- I'm using a searched CASE statement here to dynamically bin the students
-- based on their GPA brackets. I combined first and last names into a single 
-- column for cleaner reading. Handled boundaries with >= and < so that a 
-- GPA of exactly 3.7 lands in Honors and 3.0 lands in Good.
-- ===================================
SELECT 
    first_name || ' ' || last_name AS student_name,
    gpa,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


-- ===================================
-- Question A4
-- Filtering recent enrollments with a specific email domain.
-- Used the LIKE operator with a wildcard to fish out any emails ending 
-- exactly in '@email.com'. To make sure the date filter runs safely on 
-- any Oracle server regardless of local NLS settings, I passed an ANSI 
-- date literal (DATE '2024-01-01'). Lastly, sorted it chronologically 
-- using the student table's enrollment date as requested.
-- ===================================
SELECT 
    first_name || ' ' || last_name AS student_name, 
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


===================== Section B =========================

-- Question B1
-- the average employee salary by department
-- Joined employees with departments to match names with records 
-- so I used the AVG function wrapped in a ROUND statement to keep it to 
-- 2 decimal places as requested and I sorted from highest paying down to lowest
-- ===================================
SELECT d.department_name, 
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- ===================================
-- Question B2
-- total student enrollments per course
-- since we need to include courses having zero sign-ups I used a LEFT JOIN 
-- from COURSES to ENROLLMENTS. Also counting e.course_id instead of COUNT(*) is key 
-- here, because COUNT(*) would incorrectly count empty courses as having 1 enrollment.
-- ===================================
SELECT c.course_name, 
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- ===================================
-- Question B3
-- High-demand courses with more than 5 enrollments.
-- Similar to the last query, but I swapped to an INNER JOIN since we don't care 
-- about empty courses here. I added a HAVING clause after the grouping to filter 
-- out any classes that didn't meet the minimum cutoff of more than 5 students.
-- ===================================
SELECT c.course_name, 
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- ===================================
-- Question B4
-- this is students' average scores across classes
-- Joined studebts and enrollments on the student ID. By grouping on the student's 
-- details and calculating the average score
-- Then the inner join filters out anyone without any enrollments entirely
-- ===================================
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) >= 1
ORDER BY average_score DESC;


-- ===================================
-- Question B5

-- For this I did not use joins nor grouping. I just threw 
-- MAX, MIN, and AVG aggregate functions directly onto the GPA column of the 
-- STUDENTS table to calculate all three values globally in a single line.
-- ===================================
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;














