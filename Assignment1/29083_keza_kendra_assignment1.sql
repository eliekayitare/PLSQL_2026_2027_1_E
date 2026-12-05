-- ===========================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1 : SQL Mastery
-- Author       : Keza Uluat Kendra | ID: 29083
-- Schema       : lecturer @ XEPDB1
-- ===========================================

-- ===========================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ===========================================

-- A1: WHERE keeps students with GPA >= 3.5; ORDER BY gpa DESC lists the highest GPA first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: two conditions joined with AND - the department must be 'Computer Science' and credits must be 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: CASE checks the GPA from the top band down and returns the first label that matches;
--     the full name is built with the || concatenation operator.
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       CASE
         WHEN gpa >= 3.7 THEN 'Honors'
         WHEN gpa >= 3.0 THEN 'Good'
         ELSE 'Probation'
       END AS standing
FROM students
ORDER BY gpa DESC;

-- A4: LIKE '%@email.com' matches every e-mail that ends with the domain email.com;
--     DATE '2024-01-01' is an ANSI date literal, so the filter does not depend on NLS settings.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ===========================================
-- SECTION B: Aggregation and Grouping
-- ===========================================

-- B1: departments are joined to employees on the department name; AVG gives the mean salary per
--     department and ROUND(..., 2) keeps two decimals. ORDER BY uses the alias.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2: LEFT JOIN keeps courses that have no enrollment; COUNT(e.enrollment_id) counts only real
--     enrollment rows, so a course with none shows 0 instead of 1.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: GROUP BY makes one group per course; HAVING filters the groups after counting,
--     keeping only courses with more than 5 enrollments.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: WHERE e.score IS NOT NULL removes ungraded enrollments before grouping, so only students
--     with at least one score appear; AVG is rounded to 1 decimal place.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5: three aggregate functions over the whole table in one query; with no GROUP BY the result
--     is a single row with three labelled columns.
SELECT MAX(gpa)           AS highest_gpa,
       MIN(gpa)           AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ===========================================
-- SECTION C: Joins
-- ===========================================

-- C1: an INNER JOIN across ENROLLMENTS, STUDENTS and COURSES; each enrollment row is matched to
--     its student and its course, so only complete matches are returned.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
ORDER BY student_name, c.course_name;

-- C2: LEFT JOIN keeps every course even when no department has the same name;
--     the budget is NULL for those courses.
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department
ORDER BY c.department, c.course_name;

-- C3: self-join - EMPLOYEES is used twice, once as the employee (e) and once as the manager (m);
--     LEFT JOIN keeps employees without a manager. CASE checks m.employee_id IS NULL because
--     NULL || ' ' || NULL gives ' ' (not NULL) in Oracle, so NVL on the full name would not work.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE WHEN m.employee_id IS NULL THEN 'No Manager'
            ELSE m.first_name || ' ' || m.last_name END AS manager_name
FROM employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id
ORDER BY employee_name;

-- C4: anti-join - LEFT JOIN brings an enrollment row when one exists; WHERE e.enrollment_id IS NULL
--     keeps only the students for whom no enrollment row was found.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE e.enrollment_id IS NULL
ORDER BY s.student_id;

-- C5: the manager comes from DEPARTMENTS.manager_id = EMPLOYEES.employee_id; a second join on the
--     department name counts the staff. LEFT JOINs keep departments without a manager or staff,
--     COUNT(DISTINCT ...) counts each employee once, and CASE shows 'No Manager' when none is found.
SELECT d.department_name,
       CASE WHEN MAX(mgr.employee_id) IS NULL THEN 'No Manager'
            ELSE MAX(mgr.first_name || ' ' || mgr.last_name) END AS manager_name,
       COUNT(DISTINCT emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees mgr ON mgr.employee_id = d.manager_id
LEFT JOIN employees emp ON emp.department  = d.department_name
GROUP BY d.department_id, d.department_name
ORDER BY d.department_name;

-- ===========================================
-- SECTION D: Subqueries
-- ===========================================

-- D1: the inner query finds the course_id of CS202 and the middle query the student_ids enrolled in it;
--     the outer query only reads STUDENTS - no join is used.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (SELECT student_id
                     FROM enrollments
                     WHERE course_id = (SELECT course_id
                                        FROM courses
                                        WHERE course_code = 'CS202'))
ORDER BY student_name;

-- D2: correlated subquery - for each course (c) the subquery computes that course's average score
--     (it refers to c.course_id); it is compared with the overall average from an ordinary subquery.
SELECT c.course_code,
       c.course_name
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id) > (SELECT AVG(score) FROM enrollments)
ORDER BY c.course_code;

-- D3: correlated subquery - for each employee (e) the subquery finds the highest salary in the same
--     department (e2.department = e.department); ties return every top earner.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (SELECT MAX(e2.salary)
                  FROM employees e2
                  WHERE e2.department = e.department)
ORDER BY e.department;

-- D4: NOT IN with a subquery - the subquery lists every course_id that appears in ENROLLMENTS;
--     course_id is never NULL in that list (WHERE ... IS NOT NULL), so NOT IN works safely.
SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT course_id
                        FROM enrollments
                        WHERE course_id IS NOT NULL)
ORDER BY course_name;

-- ===========================================
-- SECTION E: Data Definition & Manipulation
-- ===========================================

-- E1: ALTER TABLE ... ADD creates the new column; the inline REFERENCES clause adds a foreign key
--     so every advisor_id must be an existing employee_id.
ALTER TABLE students
  ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: UPDATE multiplies the salary by 1.05 (+5%) only for employees whose department is Engineering.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3 (check first): the SELECT shows exactly the rows the DELETE below will remove.
SELECT enrollment_id, student_id, course_id, grade, score, status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3 (delete): same WHERE clause as the SELECT above, so the same rows are removed.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: CREATE OR REPLACE VIEW stores the query under the name honor_roll;
--     it keeps students with GPA >= 3.7, ordered by GPA descending.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4 (check): reads the view like a table.
SELECT * FROM honor_roll;

-- ===========================================
-- SECTION F: Bonus
-- ===========================================

-- F1: RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) restarts the ranking for every
--     distinct enrollment date (the cohort) and gives rank 1 to the highest GPA in that cohort;
--     equal GPAs share a rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;
