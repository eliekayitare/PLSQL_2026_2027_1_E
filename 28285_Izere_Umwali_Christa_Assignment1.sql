-- ============================================================================
-- ASSIGNMENT 1: SQL MASTERY
-- ============================================================================

-- ============================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ============================================================================

-- A1 (3 pts). List the first name, last name, and email of all students with a GPA of 3.5 or higher, 
-- ordered from highest to lowest GPA.
-- Explanation: Filters students using WHERE GPA >= 3.5 and sorts results descending using ORDER BY.
SELECT first_name, last_name, email, gpa
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2 (3 pts). List all courses in the "Computer Science" department that carry 4 credits, 
-- showing course name, course code, and instructor.
-- Explanation: Uses compound filtering with AND to match both department name and credit hours.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' 
  AND credits = 4;


-- A3 (4 pts). Using CASE, produce a report of every student's name and a new column standing 
-- that shows 'Honors' for GPA >= 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0.
-- Explanation: Employs a searched CASE expression to evaluate GPA ranges and assign custom category labels.
SELECT first_name || ' ' || last_name AS student_name, gpa,
  CASE 
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;


-- A4 (5 pts). List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, 
-- showing name and enrollment date, sorted by enrollment date.
-- Explanation: Uses a LIKE operator to filter string patterns for the email domain and a date literal for enrollment filtering.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


-- ============================================================================
-- SECTION B: Aggregation and Grouping
-- ============================================================================

-- B1 (4 pts). For each department, show the department name and the average salary of its employees, 
-- rounded to 2 decimal places. Order by average salary descending.
-- Explanation: Groups employee records by department, computes AVG(salary) with ROUND, and sorts descending.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


-- B2 (4 pts). Show each course's course name and how many students are enrolled in it (count of rows 
-- in ENROLLMENTS per course_id), including courses with zero enrollments. Order by enrollment count descending.
-- Explanation: Uses a LEFT JOIN starting from courses to ensure courses with 0 enrollments appear, grouped by course name.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3 (4 pts). Using HAVING, list only the courses that have more than 5 enrollments.
-- Explanation: Filters aggregated grouping results using a HAVING clause on the count aggregate.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- B4 (4 pts). For each student, show their full name and their average score across all their enrollments, 
-- but only include students who have at least one enrollment with a non-NULL score. Round the average to 1 decimal place.
-- Explanation: Joins students to enrollments, filters out NULL scores automatically via aggregate function, and rounds the result.
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) IS NOT NULL;


-- B5 (4 pts). Find the highest, lowest, and average GPA across all students in a single query, 
-- each in its own labeled column.
-- Explanation: Applies multiple aggregate functions (MAX, MIN, AVG) over the entire table simultaneously.
SELECT 
  MAX(gpa) AS highest_gpa,
  MIN(gpa) AS lowest_gpa,
  ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================================
-- SECTION C: Joins
-- ============================================================================

-- C1 (5 pts). List each enrollment as: student full name, course name, and grade. 
-- For all enrollments, using an inner join across the three relevant tables.
-- Explanation: Performs a multi-table INNER JOIN connecting students, enrollments, and courses.
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;


-- C2 (5 pts). List every course together with the department's budget for the department that offers it 
-- (match on courses.department to departments.department_name). Include courses even if no matching department budget is found.
-- Explanation: Uses a LEFT OUTER JOIN from courses to departments to preserve courses missing department rows.
SELECT c.course_name, c.department, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3 (5 pts). Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. 
-- For employees with no manager, show 'No Manager' instead of NULL.
-- Explanation: Uses a LEFT JOIN of the employees table onto itself and COALESCE to substitute NULLs with text.
SELECT 
  e.first_name || ' ' || e.last_name AS employee_name,
  COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4 (5 pts). List all students who have no enrollments at all (use a JOIN and filter for the missing side; do not use a subquery here).
-- Explanation: Uses a LEFT JOIN and filters for rows where the right-side key is NULL.
SELECT s.student_id, s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;


-- C5 (5 pts). List every department along with the name of its manager (join DEPARTMENTS.manager_id to EMPLOYEES.employee_id), 
-- and the number of employees in that department (from EMPLOYEES.department matching by name). One row per department.
-- Explanation: Combines a LEFT JOIN to find manager details and a joined aggregation to count department staff.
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

-- D1 (5 pts). Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202).
-- Explanation: Uses an IN subquery checking student IDs against enrollments and courses matching course code CS202.
SELECT first_name, last_name
FROM students
WHERE student_id IN (
  SELECT student_id
  FROM enrollments e
  JOIN courses c ON e.course_id = c.course_id
  WHERE c.course_code = 'CS202'
);


-- D2 (5 pts). Using a correlated subquery, list every course whose average enrollment score 
-- is above the overall average score across all enrollments.
-- Explanation: Correlates the average score of a specific course against the global average table-wide score.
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


-- D3 (5 pts). Find the employee(s) with the highest salary in their own department, using a correlated subquery.
-- Explanation: Evaluates each employee's salary against the maximum salary of employees sharing the same department value.
SELECT first_name, last_name, department, salary
FROM employees e1
WHERE e1.salary = (
  SELECT MAX(e2.salary)
  FROM employees e2
  WHERE e2.department = e1.department
);


-- D4 (5 pts). Using IN with a subquery, list the names of courses that have never had a single enrollment.
-- Explanation: Uses a NOT IN subquery referencing course IDs present in the enrollments table.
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

-- E1 (4 pts). Add a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id).
-- Explanation: Alters the table schema to append a foreign key column pointing to the employees table.
ALTER TABLE students ADD advisor_id NUMBER;
ALTER TABLE students ADD CONSTRAINT fk_student_advisor 
  FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);


-- E2 (4 pts). Write an UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%.
-- Explanation: Multiplies current salaries by 1.05 for all rows where department equals 'Engineering'.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;


-- E3 (3 pts). Write a DELETE statement that removes all enrollments with status = 'Active', grade 'C', and score below 73.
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


-- E4 (4 pts). Create a view called honor_roll showing full name, GPA, and enrollment date for students with GPA >= 3.7.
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

-- F1 (bonus pts). Using a window function, rank students by GPA within their own enrollment cohort.
SELECT 
  first_name || ' ' || last_name AS student_name,
  enrollment_date,
  gpa,
  RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;