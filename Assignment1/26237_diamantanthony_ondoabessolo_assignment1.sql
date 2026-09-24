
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



-- ================ Section C ================

-- ===================================
-- Question C1
-- I linked three tables together using inner joins: students, enrollments, and courses.
-- This pairs every individual enrollment record with both the specific student's 
-- name and the  name of the course they took.
-- ===================================
SELECT s.first_name || ' ' || s.last_name AS student_full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;


-- ===================================
-- Question C2
-- Here courses paired with their department budgets
-- so I used a left outer join from courses to departments matching the text names
-- This ensures that if a course belongs to a brand new department that hasn't 
-- been allocated a budget yet, the course still shows up in the final list.
-- ===================================
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- ===================================
-- Question C3
-- This is employee and manager organizational hierarchy
-- I used a self-join on the employees table here, aliasing it once as 'emp' for 
-- the worker and once as 'mgr' for their boss. Since top executives don't have a 
-- manager_id, a left join is required to keep them in the report. I wrapped the 
-- manager's name in NVL to print a clean 'No Manager' fallback string instead of leaving a blank.
-- ===================================
SELECT emp.first_name || ' ' || emp.last_name AS employee_name,
       NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name
FROM employees emp
LEFT JOIN employees mgr ON emp.manager_id = mgr.employee_id;


-- ===================================
-- Question C4
-- Inactive students with zero class enrollments.
-- To explicitly avoid subqueries as requested, I used a LEFT JOIN from STUDENTS 
-- over to ENROLLMENTS. If a student hasn't signed up for anything, their side of 
-- the join comes back entirely empty, so filtering WHERE e.student_id IS NULL catches them perfectly.
-- ===================================
SELECT s.first_name || ' ' || s.last_name AS student_name,
       s.student_id
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- ===================================
-- Question C5
-- Department summary with manager names and staff headcount.
-- This one requires linking the tables twice. First, I used a LEFT JOIN from 
-- DEPARTMENTS to EMPLOYEES using the manager IDs to pull the leader's name. 
-- Then, I set up a second LEFT JOIN back to EMPLOYEES based on the department 
-- name string to capture the staff. Using left joins here is safer because it prevents 
-- departments with zero staff or no active manager from getting completely dropped.
-- Grouping by the department and manager details lets us safely count the total 
-- staff headcount in one neat row per department.
-- ===================================
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;



-- ================ Section D ================

-- ===================================
-- Question D1
-- This command includes students taking PL/SQL Programming via nested subqueries
-- To avoid joins here as requested, I used nested, uncorrelated subqueries
-- The deepest query gets the course_id for code 'CS202', the middle one grabs all student_ids 
-- tied to that course in the ENROLLMENTS table, and the outer query finally pulls the actual 
-- student names matching those IDs
-- ===================================
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id = (
        SELECT course_id 
        FROM courses 
        WHERE course_code = 'CS202'
    )
);


-- ===================================
-- Question D2
-- Courses with above-average scores using a correlated subquery
-- For this one, the outer query targets individual courses. Then correlated subquery 
-- then calculates the average score specifically for *that* course ('WHERE e.course_id = c.course_id') 
-- and compares it against a static, deep subquery calculating the global average score 
-- across the entire database.
-- ===================================
SELECT c.course_name, c.course_code
FROM courses c
WHERE (
    SELECT AVG(e.score) 
    FROM enrollments e 
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score) 
    FROM enrollments
);


-- ===================================
-- Question D3
-- Top earners in each department via correlated subquery.
-- This query loops through every employee and compares their individual salary 
-- against the maximum salary of their specific department. The subquery is correlated 
-- because it uses 'WHERE inner_emp.department = outer_emp.department' to filter down 
-- the maximum calculations dynamically row-by-row.
-- ===================================
SELECT outer_emp.first_name || ' ' || outer_emp.last_name AS employee_name,
       outer_emp.department,
       outer_emp.salary
FROM employees outer_emp
WHERE outer_emp.salary = (
    SELECT MAX(inner_emp.salary)
    FROM employees inner_emp
    WHERE inner_emp.department = outer_emp.department
);


-- ===================================
-- Question D4
-- Empty courses using IN with a subquery.
-- I used the NOT IN operator paired with a subquery that pulls every single course_id 
-- present in the ENROLLMENTS table. If a course_id from the main COURSES table isn't found 
-- anywhere in that list, it means it has never had a single student enroll, and it pops 
-- right up in our report.
-- ===================================
SELECT course_name, course_code
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);





-- ================ Section E ================

-- ===================================
-- Question E1
-- I altering the students table to link a faculty advisor,
-- I ran an ALTER TABLE command to add a new numeric column called 'advisor_id', 
-- I also appended an inline foreign key constraint that references the 'employee_id' 
-- inside our 'employees' table, ensuring database integrity
-- ===================================
ALTER TABLE students 
ADD advisor_id NUMBER CONSTRAINT fk_student_advisor REFERENCES employees(employee_id);


-- ===================================
-- Question E2
-- Department-wide salary raise for Engineering staff,
-- the simple update statement targeted at the employees table. It filters for records 
-- belonging strictly to the 'Engineering' department and multiplies their existing 
-- salaries by 1.05 to give them that 5% bump.
-- ===================================
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- ===================================
-- Question E3
-- Purging low-performing active student records.
-- First I wrote a safe SELECT query to preview exactly which active rows had 
-- a 'C' grade and fell below the 73 score threshold. Once verified, I ran the 
-- identical condition inside a DELETE block to clear them out safely.
-- ===================================
-- Safe Preview Verification Query
SELECT enrollment_id, student_id, course_id, status, grade, score
FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;


-- ===================================
-- Question E4
-- To create and validate the Honor Roll database view
-- I compiled a saved database VIEW named 'honor_roll' containing the subset logic 
-- for top-tier students. An interesting note for Oracle: ORDER BY is allowed inside 
-- view definitions (Oracle 8i+), which guarantees the output sorts automatically 
-- whenever we pull from it with a basic select.
-- ===================================
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;




-- ================ Section F ================

-- ===================================
-- Question F1
-- I'm using the DENSE_RANK() window function here because it handles ties 
-- smoothly without skipping numbers. Meaning, if two students tie for rank 1, the next 
-- student is cleanly marked as rank 2. Using PARTITION BY enrollment_date, 
-- the ranking calculations for every unique calendar date group is reset
-- ===================================
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_gpa_rank
FROM students;
















































