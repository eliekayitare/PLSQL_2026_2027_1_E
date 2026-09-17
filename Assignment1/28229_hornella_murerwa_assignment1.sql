-- ============================================================
-- Assignment 1: SQL Mastery
-- Student: Hornella Murerwa
-- Student ID: 28229
-- Branch: 28229_hornella_murerwa_assignment1
-- Database: XEPDB1, lecturer user
-- ============================================================


-- ============ Section A: Filtering, Sorting, Expressions ============

-- A1 (3 pts): Students with GPA >= 3.5, highest GPA first.
-- WHERE filters rows where GPA is high enough; ORDER BY DESC sorts
-- highest GPA at the top. Only the requested columns are selected.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2 (3 pts): 4-credit courses in the Computer Science department.
-- Two conditions combined with AND. Only the requested columns shown.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3 (4 pts): Categorize students into Honors / Good / Probation using CASE.
-- CASE evaluates WHEN clauses top-down, so the highest bracket is tested first.
SELECT first_name, last_name,
  CASE
    WHEN gpa >= 3.7                 THEN 'Honors'
    WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;


-- A4 (5 pts): Students with @email.com emails enrolled on/after 1-JAN-2024.
-- LIKE '%@email.com' anchors the domain at the end of the email string.
-- DATE '2024-01-01' is Oracle's ANSI date literal for a fixed date.
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;



-- ============ Section B: Aggregation & Grouping ============

-- B1 (4 pts): Average salary per department, rounded to 2 decimals,
-- ordered highest average first. JOIN matches employees to their
-- department by name (both tables store the department as VARCHAR2).
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


-- B2 (4 pts): Enrollment count per course, including zero-enrollment
-- courses. LEFT JOIN keeps every course; COUNT(en.enrollment_id)
-- returns 0 for courses with no rows in ENROLLMENTS.
SELECT c.course_name,
       COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3 (4 pts): Courses with more than 5 enrollments. HAVING is required
-- because we filter on an aggregate (COUNT); WHERE cannot do this.
SELECT c.course_name,
       COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5;


-- B4 (4 pts): Average score per student, only students with at least
-- one non-NULL score. AVG ignores NULLs; HAVING COUNT(score) >= 1
-- filters out students whose scores are all NULL. Full name built
-- with || string concatenation. Rounded to 1 decimal.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(en.score), 1) AS avg_score
FROM students s
JOIN enrollments en ON en.student_id = s.student_id
GROUP BY s.first_name, s.last_name
HAVING COUNT(en.score) >= 1;


-- B5 (4 pts): Highest, lowest, and average GPA across all students,
-- each in its own aliased column. No GROUP BY needed — aggregates
-- over the whole table.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;



-- ============ Section C: Joins ============

-- C1 (5 pts): Each enrollment as student full name, course name, grade.
-- Inner join across STUDENTS, ENROLLMENTS, COURSES — only rows where
-- all three tables match are returned (i.e., real enrollments).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       en.grade
FROM enrollments en
JOIN students s ON s.student_id = en.student_id
JOIN courses  c ON c.course_id  = en.course_id;


-- C2 (5 pts): Every course with the budget of its offering department.
-- LEFT JOIN keeps all courses even if no department matches the
-- course's department name. Unmatched budget shows as NULL.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3 (5 pts): Self join EMPLOYEES to list each employee next to their
-- manager. LEFT JOIN keeps employees with no manager (e.g., the CEO).
-- NVL replaces the resulting NULL manager name with 'No Manager'.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4 (5 pts): Students with NO enrollments. Anti-join pattern using
-- LEFT JOIN + WHERE ... IS NULL. No subquery per task instructions.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments en ON en.student_id = s.student_id
WHERE en.student_id IS NULL;


-- C3 (5 pts): Self join EMPLOYEES to list each employee next to their
-- manager. LEFT JOIN keeps employees with no manager (e.g., the CEO).
-- CASE checks manager_id for NULL first — cleaner than NVL on a
-- concatenation (Oracle returns a space for NULL || ' ' || NULL, not NULL).
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
         WHEN e.manager_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- ============ Section D: Subqueries ============

-- D1 (5 pts): Students enrolled in CS202, using a subquery (not a join).
-- The inner-most subquery gets the course_id for CS202; the middle
-- subquery gets the student_ids enrolled in that course; the outer
-- query filters STUDENTS by those ids.
SELECT first_name, last_name
FROM students
WHERE student_id IN (
  SELECT en.student_id
  FROM enrollments en
  WHERE en.course_id = (
    SELECT c.course_id FROM courses c WHERE c.course_code = 'CS202'
  )
);


-- D2 (5 pts): Courses whose average enrollment score is above the
-- overall average score across all enrollments. The inner subquery is
-- correlated because it references c.course_id from the outer query.
SELECT c.course_name
FROM courses c
WHERE (
  SELECT AVG(en.score)
  FROM enrollments en
  WHERE en.course_id = c.course_id
) > (
  SELECT AVG(score) FROM enrollments
);


-- D3 (5 pts): Employee(s) with the highest salary in their own department,
-- using a correlated subquery. Inner query re-runs per outer row and
-- uses e.department from the outer query.
SELECT e.first_name, e.last_name, e.salary, e.department
FROM employees e
WHERE e.salary = (
  SELECT MAX(e2.salary)
  FROM employees e2
  WHERE e2.department = e.department
);


-- D4 (5 pts): Courses that have never had a single enrollment, using
-- IN with a subquery. Filter out NULLs in the subquery to avoid the
-- classic NOT IN + NULL trap that would return zero rows.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
  SELECT course_id FROM enrollments WHERE course_id IS NOT NULL
);



-- ============ Section E: DDL & DML ============

-- E1 (4 pts): Add advisor_id column to STUDENTS, foreign key to
-- EMPLOYEES(employee_id). Two ALTER TABLE statements: one adds the
-- column, one adds the FK constraint.
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);


-- E2 (4 pts): Raise salary of every employee in Engineering by 5%.
-- Both EMPLOYEES and DEPARTMENTS store department as a name, so no
-- join is needed — just filter on 'Engineering'.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3 (3 pts): Confirm which rows will be deleted, then delete them.
-- Step 1: SELECT to preview the rows.
SELECT * FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Step 2: DELETE those rows.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4 (4 pts): Create view honor_roll with high-GPA students.
-- Oracle doesn't allow ORDER BY inside a view definition, so we omit
-- it here and order in the calling query instead.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

-- Verify the view.
SELECT * FROM honor_roll ORDER BY gpa DESC;





-- ============ Section F: Bonus - Window Function ============

-- F1 (bonus pts): Rank students by GPA within their enrollment cohort.
-- PARTITION BY enrollment_date restarts the rank for each distinct
-- cohort. DENSE_RANK gives no gaps in ties (1,2,2,3) — cleaner than
-- RANK which skips (1,2,2,4).
SELECT s.first_name || ' ' || s.last_name AS student_name,
       s.enrollment_date,
       s.gpa,
       DENSE_RANK() OVER (
         PARTITION BY s.enrollment_date
         ORDER BY s.gpa DESC
       ) AS gpa_rank
FROM students s
ORDER BY s.enrollment_date, gpa_rank;