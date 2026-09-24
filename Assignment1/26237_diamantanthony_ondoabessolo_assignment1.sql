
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











