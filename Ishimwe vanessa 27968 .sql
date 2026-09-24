
-- INSY 8311 - Assignment 1: Core SQL
-- Schema: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
-- Run as the LECTURER user against XEPDB1
-- ============================================================



-- SECTION A: Filtering, Sorting, and Expressions
-- ============================================================

-- A1: Students with GPA >= 3.5, showing first name, last name, email,
-- ordered from highest to lowest GPA.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: Computer Science courses worth 4 credits, showing course name,
-- course code, and instructor.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3: Every student's name plus a CASE-derived "standing" column:
-- Honors (GPA >= 3.7), Good (3.0-3.69), Probation (below 3.0).
-- Conditions are evaluated top-down, so checking >= 3.7 first
-- means the next branch only catches the 3.0-3.69 range.
SELECT
    first_name || ' ' || last_name AS student_name,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


-- A4: Students with an email.com address who enrolled on/after 1-Jan-2024,
-- using enrollment_date from STUDENTS (not ENROLLMENTS), sorted by
-- enrollment date.
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- SECTION B: Aggregation and Grouping

-- B1: Average salary per department, rounded to 2 decimals,
-- ordered highest average first.
SELECT
    department,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


-- B2: Every course's name and its enrollment count, including courses
-- with zero enrollments. LEFT JOIN keeps courses with no matching
-- enrollment rows; COUNT(e.enrollment_id) counts 0 for those instead
-- of COUNT(*), which would wrongly count 1 for the unmatched NULL row.
SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3: Courses with more than 5 enrollments, filtered with HAVING
-- (a WHERE clause can't filter on an aggregate result).
SELECT
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- B4: Each student's average score, but only for students with at
-- least one non-NULL score. Filtering e.score IS NOT NULL in the WHERE
-- clause before grouping means a student whose scores are all NULL
-- has no rows left to aggregate, so they're automatically excluded.
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


-- B5: Highest, lowest, and average GPA across all students,
-- each as its own labeled column in one query.
SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;



-- SECTION C: Joins


-- C1: Every enrollment as student name, course name, and grade,
-- using an inner join across STUDENTS, ENROLLMENTS, and COURSES.
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;


-- C2: Every course with its department's budget, matched by name
-- (courses.department to departments.department_name). LEFT JOIN
-- keeps courses even when no matching department budget exists.
SELECT
    c.course_name,
    d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3: Self-join on EMPLOYEES to pair each employee with their
-- manager's name. LEFT JOIN preserves employees with no manager,
-- and NVL substitutes 'No Manager' for the NULL that results.
SELECT
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4: Students with no enrollments at all, found via a LEFT JOIN
-- and filtering for the missing (NULL) side -- no subquery used,
-- as required.
SELECT
    s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;


-- C5: One row per department, with its manager's name (joined via
-- DEPARTMENTS.manager_id = EMPLOYEES.employee_id) and its employee
-- headcount (joined via EMPLOYEES.department = DEPARTMENTS.department_name).
SELECT
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;



 SECTION D: Subqueries

-- D1: Students enrolled in "PL/SQL Programming" (CS202), found with
-- a subquery (not a join) that returns the matching student_ids.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    JOIN courses c ON e.course_id = c.course_id
    WHERE c.course_code = 'CS202'
);


-- D2: Courses whose average enrollment score is above the overall
-- average score across all enrollments. The inner subquery is
-- correlated -- it re-runs per outer row, filtered to that course's
-- own enrollments via c.course_id.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score) FROM enrollments
);


-- D3: Employee(s) with the highest salary in their own department,
-- using a correlated subquery: e1's salary must equal the max salary
-- among employees who share e1's department.
SELECT
    e1.first_name || ' ' || e1.last_name AS employee_name,
    e1.department,
    e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e1.department
);


-- D4: Courses that have never had a single enrollment, using IN
-- (as NOT IN) with a subquery of course_ids that do appear in
-- ENROLLMENTS. The IS NOT NULL guard avoids NOT IN silently
-- returning zero rows if the subquery ever produced a NULL.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);


SECTION E: Data Definition & Manipulation

-- E1: Add advisor_id to STUDENTS, referencing EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);


-- E2: Give every Engineering-department employee a 5% raise.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: Confirm which rows would be deleted first...
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- ...then delete exactly those rows.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4: View of students with GPA >= 3.7, ordered by GPA descending.
CREATE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Query used to check the view.
SELECT * FROM honor_roll;


-- SECTION F: Bonus - Window Function
-- ============================================================

-- F1: Rank students by GPA within their enrollment-date cohort
-- (each distinct STUDENTS.enrollment_date treated as a cohort),
-- using RANK() so tied GPAs share a rank.
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;