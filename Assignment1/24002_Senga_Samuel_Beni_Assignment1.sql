--SECTION A 
--1
SELECT 
    first_name,
    last_name,
    email
FROM 
    students
WHERE 
    gpa >= 3.5
ORDER BY 
    gpa DESC;
-- Retrieve students with GPA >= 3.5, sorted descending by GPA

--2
SELECT 
    course_name,
    course_code,
    instructor
FROM 
    courses
WHERE 
    department = 'Computer Science'
    AND credits = 4;
-- Filter for 4-credit Computer Science department courses

--3
SELECT 
    first_name,
    last_name,
    gpa,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM 
    students;
-- Classify student standing based on GPA using a CASE expression

--4
SELECT 
    first_name,
    last_name,
    enrollment_date
FROM 
    students
WHERE 
    email LIKE '%@email.com'
    AND enrollment_date >= '01-JAN-2024'
ORDER BY 
    enrollment_date ASC;
-- Filter students by email domain ending in '@email.com' and 
--enrollment date on/after Jan 1, 2024

--SECTION B

--1
SELECT 
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM 
    employees e
JOIN 
    departments d ON e.department = d.department_name
GROUP BY 
    d.department_name
ORDER BY 
    avg_salary DESC;
---- Calculate the average employee salary per department, rounded 
--to 2 decimal places

--2
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrollments
FROM 
    courses c
LEFT JOIN 
    enrollments e ON c.course_id = e.course_id
GROUP BY 
    c.course_id, 
    c.course_name
ORDER BY 
    total_enrollments DESC;
-- Count total enrollments per course using a LEFT JOIN to keep courses 
--with 0 enrollments

--3
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrollments
FROM 
    courses c
JOIN 
    enrollments e ON c.course_id = e.course_id
GROUP BY 
    c.course_id, 
    c.course_name
HAVING 
    COUNT(e.enrollment_id) > 5;
-- Filter aggregated enrollment counts using HAVING to only 
--return courses with > 5 enrollments

--4
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS avg_score
FROM 
    students s
JOIN 
    enrollments e ON s.student_id = e.student_id
WHERE 
    e.score IS NOT NULL
GROUP BY 
    s.student_id, 
    s.first_name, 
    s.last_name;
-- Calculate average score per student for students having non-NULL scores

--5
SELECT 
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM 
    students;
-- Aggregate highest, lowest, and overall average student GPA into a 
--single summary row

--SECTION C
--1
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    c.course_name,
    e.grade
FROM 
    enrollments e
INNER JOIN 
    students s ON e.student_id = s.student_id
INNER JOIN 
    courses c ON e.course_id = c.course_id;
-- Join students, enrollments, and courses to display full enrollment records
--2
SELECT 
    c.course_name,
    d.budget
FROM 
    courses c
LEFT JOIN 
    departments d ON c.department = d.department_name;
---- Join courses with departments on department name, including courses 
--without a matching department

--3
SELECT 
    e.first_name || ' ' || e.last_name AS employee_name,
    COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM 
    employees e
LEFT JOIN 
    employees m ON e.manager_id = m.employee_id;
-- Perform a self-join on employees to show managers, handling NULL 
--manager cases with COALESCE / NVL

--4
SELECT 
    s.first_name || ' ' || s.last_name AS full_name
FROM 
    students s
LEFT JOIN 
    enrollments e ON s.student_id = e.student_id
WHERE 
    e.enrollment_id IS NULL;
-- Identify students without any enrollments using a LEFT JOIN and
--checking for NULL in the join target

--5
SELECT 
    d.department_name,
    m.first_name || ' ' || m.last_name AS manager_name,
    COUNT(e.employee_id) AS total_employees
FROM 
    departments d
LEFT JOIN 
    employees m ON d.manager_id = m.employee_id
LEFT JOIN 
    employees e ON d.department_name = e.department
GROUP BY 
    d.department_id, 
    d.department_name, 
    m.first_name, 
    m.last_name;
-- Summarize each department with its manager's name 
--and total headcount of employees

--SECTION D
--1
SELECT 
    first_name,
    last_name
FROM 
    students
WHERE 
    student_id IN (
        SELECT 
            student_id
        FROM 
            enrollments
        WHERE 
            course_id = (
                SELECT course_id 
                FROM courses 
                WHERE course_code = 'CS202'
            )
    );
-- Retrieve student names using a subquery to find
--student IDs enrolled in course code CS202

--2
SELECT 
    c.course_id,
    c.course_name
FROM 
    courses c
WHERE 
    (
        SELECT AVG(e1.score)
        FROM enrollments e1
        WHERE e1.course_id = c.course_id
    ) > (
        SELECT AVG(e2.score)
        FROM enrollments e2
    );
-- Find courses where the course's average score exceeds the grand 
--average across all enrollments

--3
SELECT 
    e.first_name,
    e.last_name,
    e.department,
    e.salary
FROM 
    employees e
WHERE 
    e.salary = (
        SELECT MAX(e2.salary)
        FROM employees e2
        WHERE e2.department = e.department
    );
-- Return employees whose salary equals the maximum salary within
--their respective department

--4
SELECT 
    course_name
FROM 
    courses
WHERE 
    course_id NOT IN (
        SELECT DISTINCT course_id 
        FROM enrollments 
        WHERE course_id IS NOT NULL
    );
-- Retrieve names of courses whose course_id does not appear 
--in the enrollments table

--SECTION E
--1
ALTER TABLE students DROP COLUMN advisor_id;
ALTER TABLE students 
ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES 
employees(employee_id);
-- Step 1: Drop the existing column
-- Step 2: Then we Re add the column with the constraint
--2
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
-- Increase salary by 5% for all employees in the Engineering department

--3
-- Step 1: Verification SELECT query to preview rows targeted for deletion
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
-- Step 2: DELETE statement to remove targeted enrollment records
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

--4
-- First od all Create a view containing students with GPA >= 3.7 
--ordered descending
CREATE OR REPLACE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM 
    students
WHERE 
    gpa >= 3.7
ORDER BY 
    gpa DESC;
    
-- Verification query to test the honor_roll view
SELECT * FROM honor_roll;

--SECTION F
SELECT 
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (
        PARTITION BY enrollment_date 
        ORDER BY gpa DESC
    ) AS cohort_rank
FROM 
    students;
    
-- This Ranks students by GPA within each distinct enrollment date 
--cohort using DENSE_RANK()
