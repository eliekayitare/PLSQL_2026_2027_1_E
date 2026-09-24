-- ============================================================================
-- ASSIGNMENT 1: SQL MASTERY
-- ============================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ============================================================================

-- A1. Filters students using WHERE GPA >= 3.5 and sorts results descending using ORDER BY.
SELECT first_name, last_name, email, gpa
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2. Uses compound filtering with AND to match both department name and credit hours.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' 
  AND credits = 4;


-- A3. Employs a searched CASE expression to evaluate GPA ranges and assign custom category labels.
SELECT first_name || ' ' || last_name AS student_name, gpa,
  CASE 
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;


-- A4. Uses a LIKE operator to filter string patterns for the email domain and a date literal for enrollment filtering.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


-- ============================================================================
-- SECTION B: Aggregation and Grouping
-- ============================================================================

-- B1. Groups employee records by department, computes AVG(salary) with ROUND, and sorts descending.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


-- B2. Uses a LEFT JOIN starting from courses to ensure courses with 0 enrollments appear, grouped by course name.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3. Filters aggregated grouping results using a HAVING clause on the count aggregate.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- B4. Joins students to enrollments, filters out NULL scores automatically via aggregate function, and rounds the result.
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) IS NOT NULL;


-- B5. Applies multiple aggregate functions (MAX, MIN, AVG) over the entire table simultaneously.
SELECT 
  MAX(gpa) AS highest_gpa,
  MIN(gpa) AS lowest_gpa,
  ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================================
-- SECTION C: Joins
-- ============================================================================

-- C1. Performs a multi-table INNER JOIN connecting students, enrollments, and courses.
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;


-- C2. Uses a LEFT OUTER JOIN from courses to departments to preserve courses missing department rows.
SELECT c.course_name, c.department, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3. Uses a LEFT JOIN of the employees table onto itself and COALESCE to substitute NULLs with text.
SELECT 
  e.first_name || ' ' || e.last_name AS employee_name,
  COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4. Uses a LEFT JOIN and filters for rows where the right-side key is NULL.
SELECT s.student_id, s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;


-- C5. Combines a LEFT JOIN to find manager details and a joined aggregation to count department staff.
SELECT 
  d.department_name,
  COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
  COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;


-- ============================================================================
-- SECTION D: Subqueries
-- ============================================================================

-- D1. Uses an IN subquery checking student IDs against enrollments and courses matching course code CS202.
SELECT first_name, last_name
FROM students
WHERE student_id IN (
  SELECT student_id
  FROM enrollments e
  JOIN courses c ON e.course_id = c.course_id
  WHERE c.course_code = 'CS202'
);


-- D2. Correlates the average score of a specific course against the global average table-wide score.
SELECT c.course_code, c.course_name
FROM courses c
WHERE (
  SELECT AVG(e.score)
  FROM enrollments e
  WHERE e.course_id = c.course_id
) > (
  SELECT AVG(score)
  FROM enrollments
);


-- D3. Evaluates each employee's salary against the maximum salary of employees sharing the same department value.
SELECT first_name, last_name, department, salary
FROM employees e1
WHERE e1.salary = (
  SELECT MAX(e2.salary)
  FROM employees e2
  WHERE e2.department = e1.department
);


-- D4. Uses a NOT IN subquery referencing course IDs present in the enrollments table.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
  SELECT DISTINCT course_id 
  FROM enrollments 
  WHERE course_id IS NOT NULL
);


-- ============================================================================
-- SECTION E: Data Definition & Manipulation
-- ============================================================================

-- E1. Alters the table schema to append a foreign key column pointing to the employees table.
ALTER TABLE students ADD advisor_id NUMBER;
ALTER TABLE students ADD CONSTRAINT fk_student_advisor 
  FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);


-- E2. Multiplies current salaries by 1.05 for all rows where department equals 'Engineering'.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;


-- E3. Write a DELETE statement that removes all enrollments with status = 'Active', grade 'C', and score below 73.
-- Confirmation SELECT statement:
SELECT * 
FROM enrollments 
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- Actual DELETE statement:
DELETE FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

COMMIT;


-- E4. Create a view called honor_roll showing full name, GPA, and enrollment date for students with GPA >= 3.7.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Query to check the view:
SELECT * FROM honor_roll;


-- ============================================================================
-- SECTION F: Bonus (Extra Credit)
-- ============================================================================

-- F1. Using a window function, rank students by GPA within their own enrollment cohort.
SELECT 
  first_name || ' ' || last_name AS student_name,
  enrollment_date,
  gpa,
  RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;