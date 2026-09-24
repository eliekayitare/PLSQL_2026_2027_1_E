29545_shema_cedric_assignment1.sql

-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
--=============================================================

-- Query A1 Explanation:
-- Filters the 'students' table for records where the 'gpa' column is greater than or equal to 3.5.
-- Uses the 'ORDER BY' clause with 'DESC' keyword to sort the results from highest to lowest GPA.
SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;


-- Query A2 Explanation:
-- Filters 'courses' using the 'WHERE' clause combined with the 'AND' logical operator.
-- Restricts output to courses belonging to 'Computer Science' with exactly 4 credits.
SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' 
  AND credits = 4;


-- Query A3 Explanation:
-- Uses a conditional 'CASE' statement to create an evaluated column named 'standing'.
-- Evaluates GPA thresholds: >= 3.7 returns 'Honors', >= 3.0 returns 'Good', otherwise defaults to 'Probation'.
SELECT first_name, last_name, 
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors' 
           WHEN gpa >= 3.0 THEN 'Good' 
           ELSE 'Probation' 
       END AS standing 
FROM students;


-- Query A4 Explanation:
-- Uses 'LIKE' operator with wildcards ('%@email.com') to match email patterns ending in @email.com.
-- Filters enrollment dates on or after January 1, 2024 (DATE literal) and sorts chronologically using 'ORDER BY ... ASC'.
SELECT first_name, last_name, enrollment_date 
FROM students 
WHERE email LIKE '%@email.com' 
  AND enrollment_date >= DATE '2024-01-01' 
ORDER BY enrollment_date ASC;


-- ============================================================
-- SECTION B: AGGREGATION AND GROUPING
-- ============================================================

-- Query B1 Explanation:
-- Joins 'employees' and 'departments' tables using 'JOIN ... ON'.
-- Applies aggregate 'AVG()' on salary per department using 'GROUP BY', and rounds the average salary to 2 decimal places using 'ROUND()'.
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS avg_salary 
FROM employees e 
JOIN departments d ON e.department = d.department_name 
GROUP BY d.department_name 
ORDER BY avg_salary DESC;


-- Query B2 Explanation:
-- Uses 'LEFT JOIN' between 'courses' and 'enrollments' to ensure courses without enrolled students are retained.
-- Counts total enrollments per course using 'COUNT(enrollment_id)' combined with 'GROUP BY'.
SELECT c.course_name, COUNT(e.enrollment_id) AS student_count 
FROM courses c 
LEFT JOIN enrollments e ON c.course_id = e.course_id 
GROUP BY c.course_id, c.course_name 
ORDER BY student_count DESC;


-- Query B3 Explanation:
-- Performs an 'INNER JOIN' between 'courses' and 'enrollments'.
-- Uses the 'HAVING' clause to filter group aggregates, returning only courses with more than 5 total student enrollments.
SELECT c.course_name, COUNT(e.enrollment_id) AS student_count 
FROM courses c 
JOIN enrollments e ON c.course_id = e.course_id 
GROUP BY c.course_id, c.course_name 
HAVING COUNT(e.enrollment_id) > 5;


-- Query B4 Explanation:
-- Concatenates student first and last names into 'full_name' using string concatenation operator '||'.
-- Calculates rounded average scores per student, filtering for students who have at least 1 score entry using 'HAVING COUNT(e.score) >= 1'.
SELECT s.first_name || ' ' || s.last_name AS full_name, 
       ROUND(AVG(e.score), 1) AS avg_score 
FROM students s 
JOIN enrollments e ON s.student_id = e.student_id 
GROUP BY s.student_id, s.first_name, s.last_name 
HAVING COUNT(e.score) >= 1;


-- Query B5 Explanation:
-- Applies statistical aggregation functions 'MAX()', 'MIN()', and 'ROUND(AVG(), 2)' across all student GPA records.
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa 
FROM students;


-- ============================================================
-- SECTION C: JOINS
-- ============================================================

-- Query C1 Explanation:
-- Performs a multi-table 'INNER JOIN' connecting 'students', 'enrollments', and 'courses'.
-- Concatenates full student name and retrieves assigned course names along with final grades.
SELECT s.first_name || ' ' || s.last_name AS student_name, 
       c.course_name, 
       e.grade 
FROM students s 
INNER JOIN enrollments e ON s.student_id = e.student_id 
INNER JOIN courses c ON e.course_id = c.course_id;


-- Query C2 Explanation:
-- Performs a 'LEFT JOIN' from 'courses' to 'departments' matching department names.
-- Displays course details along with corresponding department budget figures.
SELECT c.course_name, c.department, d.budget 
FROM courses c 
LEFT JOIN departments d ON c.department = d.department_name;


-- Query C3 Explanation:
-- Uses a 'SELF JOIN' on the 'employees' table, referencing 'manager_id' to 'employee_id'.
-- Applies 'NVL()' and 'TRIM()' functions to display 'No Manager' if the manager ID reference is NULL.
SELECT e.first_name || ' ' || e.last_name AS employee_name, 
       NVL(TRIM(m.first_name || ' ' || m.last_name), 'No Manager') AS manager_name 
FROM employees e 
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- Query C4 Explanation:
-- Executes an outer join ('LEFT JOIN') between 'students' and 'enrollments'.
-- Filters for 'e.enrollment_id IS NULL' to isolate students who have no enrolled courses.
SELECT s.first_name || ' ' || s.last_name AS student_name, s.student_id 
FROM students s 
LEFT JOIN enrollments e ON s.student_id = e.student_id 
WHERE e.enrollment_id IS NULL;


-- Query C5 Explanation:
-- Uses multiple 'LEFT JOIN' operations connecting departments with manager details and department workforce employees.
-- Uses 'NVL()' to handle missing manager names and 'COUNT()' to sum total employees per department.
SELECT d.department_name, 
       NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name, 
       COUNT(emp.employee_id) AS total_employees 
FROM departments d 
LEFT JOIN employees mgr ON d.manager_id = mgr.employee_id 
LEFT JOIN employees emp ON d.department_name = emp.department 
GROUP BY d.department_id, d.department_name, mgr.first_name, mgr.last_name;


-- ============================================================
-- SECTION D: SUBQUERIES
-- ============================================================

-- Query D1 Explanation:
-- Utilizes a nested subquery structure: inner subquery retrieves the 'course_id' for code 'CS202',
-- secondary subquery finds matching 'student_id' values from 'enrollments', and outer query pulls student full names.
SELECT first_name || ' ' || last_name AS student_name 
FROM students 
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);


-- Query D2 Explanation:
-- Uses a correlated subquery in the 'WHERE' clause to compute average scores per specific course,
-- comparing it against an uncorrelated subquery computing the overall average score across all enrollments.
SELECT c.course_name 
FROM courses c 
WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id) > (SELECT AVG(score) FROM enrollments);


-- Query D3 Explanation:
-- Employs a correlated subquery that determines the maximum salary within each employee's respective department,
-- filtering the outer query to return only the highest-paid employee(s) per department.
SELECT e.first_name || ' ' || e.last_name AS employee_name, e.department, e.salary 
FROM employees e 
WHERE e.salary = (
    SELECT MAX(m.salary) 
    FROM employees m 
    WHERE m.department = e.department
);


-- Query D4 Explanation:
-- Uses the 'NOT IN' logical operator with a subquery selecting enrolled 'course_id' values.
-- Explicitly includes 'WHERE course_id IS NOT NULL' inside the subquery to ensure correct multi-value evaluation.
SELECT course_name 
FROM courses 
WHERE course_id NOT IN (
    SELECT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);


-- ============================================================
-- SECTION E: DATA DEFINITION & MANIPULATION
-- ============================================================

-- Query E1 Explanation:
-- Executes DDL command 'ALTER TABLE' to add an 'advisor_id' column to the 'students' table,
-- establishing a foreign key constraint referencing 'employee_id' in the 'employees' table.
ALTER TABLE students ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);


-- Query E2 Explanation:
-- Executes DML command 'UPDATE' to modify salary fields in the 'employees' table.
-- Multiplies salary by 1.05 to apply a 5% raise specifically for employees in the 'Engineering' department.
UPDATE employees 
SET salary = salary * 1.05 
WHERE department = 'Engineering';


-- Query E3 Explanation:
-- Executes DML command 'DELETE' to remove rows from 'enrollments' matching three logical conditions:
-- 'status' = 'Active', letter grade 'C', and numerical score strictly under 73.
DELETE FROM enrollments 
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;


-- Query E4 Explanation:
-- Uses DDL 'CREATE OR REPLACE VIEW' to construct a virtual table named 'honor_roll'.
-- Filters students with GPA >= 3.7 ordered descending. Followed by a SELECT query to verify view data.
CREATE OR REPLACE VIEW honor_roll AS 
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date 
FROM students 
WHERE gpa >= 3.7 
ORDER BY gpa DESC;

-- Query to verify contents of the newly created view:
SELECT * FROM honor_roll;


-- ============================================================
-- SECTION F: ADVANCED RANKING
-- ============================================================

-- Query F1 Explanation:
-- Uses the analytic window function 'DENSE_RANK()'.
-- Partitions data by 'enrollment_date' and orders within each cohort partition by 'gpa DESC' to rank students.
SELECT first_name || ' ' || last_name AS student_name, 
       enrollment_date, 
       gpa, 
       DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank 
FROM students; 