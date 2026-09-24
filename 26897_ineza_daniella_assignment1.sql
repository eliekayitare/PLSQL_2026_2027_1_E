-- =============================================================================
-- Course Code and Name : INSY 8311 – Database Development with PL/SQL
-- Assignment           : Assignment 1 – SQL Mastery
-- Student ID           : 26897
-- Student Name         : Ineza Daniella
-- Branch               : 26897_Ineza_Daniella_assignment1
-- Database             : Oracle Database 21c XE  |  Pluggable DB: XEPDB1
-- Schema / User        : LECTURER
-- Submission Date      : 20 September 2026
-- =============================================================================
-- HOW TO RUN:
--   Connect as the LECTURER user on XEPDB1 in SQL Developer.
--   Highlight any single query and press F9 (Run Statement) to execute it.
--   Alternatively, run the entire script with F5 (Run Script).
--   DML statements (E2, E3) use SAVEPOINT so you can inspect before committing.
--   Replace ROLLBACK with COMMIT once you are satisfied with the results.
-- =============================================================================

--------------------------------------------------------------------------------
-- SECTION A: Filtering, Sorting, and Expressions (15 pts)
--------------------------------------------------------------------------------

-- Task A1 (3 pts)
-- List the first name, last name, and email of all students with a GPA of 3.5
-- or higher, ordered from highest to lowest GPA.
-- Technique: Simple WHERE filter using the >= comparison operator.
--            ORDER BY gpa DESC places the highest GPA at the top.
--            The gpa column is also included so the ordering is visible.
SELECT
    first_name,
    last_name,
    email,
    gpa
FROM STUDENTS
WHERE  gpa >= 3.5
ORDER BY gpa DESC;

-- Task A2 (3 pts)
-- List all courses in the "Computer Science" department carrying 4 credits.
-- Show course name, course code, and instructor.
-- Technique: Compound WHERE clause with AND combines two equality predicates.
--            String literals in Oracle SQL are case-sensitive; 'Computer Science'
--            must match exactly what is stored in the department column.
SELECT
    course_name,
    course_code,
    instructor
FROM COURSES
WHERE  department = 'Computer Science'
  AND  credits    = 4;

-- Task A3 (4 pts)
-- Produce a report of every student's name and a standing column:
--   'Honors'    for GPA >= 3.7
--   'Good'      for GPA between 3.0 and 3.69
--   'Probation' for GPA below 3.0
-- Technique: Searched CASE expression is evaluated top-to-bottom.
--            Testing >= 3.7 first prevents 3.7+ GPAs from falling into 'Good'.
--            The ELSE clause acts as a catch-all for any GPA < 3.0.
SELECT
    first_name || ' ' || last_name  AS student_name,
    gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE                 'Probation'
    END                             AS standing
FROM STUDENTS
ORDER BY gpa DESC;

-- Task A4 (5 pts)
-- List students whose email domain is @email.com AND who enrolled on or
-- after 01-JAN-2024. Show name and enrollment_date sorted ascending.
-- Uses enrollment_date from STUDENTS (not ENROLLMENTS, per the task).
-- Technique: LIKE '%@email.com' matches any prefix before the domain.
--            DATE '2024-01-01' is ANSI date syntax, safe across NLS settings.
--            Combining both conditions with AND returns only students who
--            satisfy both predicates simultaneously.
SELECT
    first_name || ' ' || last_name  AS student_name,
    enrollment_date
FROM STUDENTS
WHERE  email           LIKE '%@email.com'
  AND  enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


--------------------------------------------------------------------------------
-- SECTION B: Aggregation and Grouping (20 pts)
--------------------------------------------------------------------------------

-- Task B1 (4 pts)
-- For each department, show the department name and average employee salary
-- rounded to 2 decimal places. Order by average salary descending.
-- Technique: GROUP BY collapses all employees into one row per department.
--            AVG(salary) computes the mean salary for each group.
--            ROUND(result, 2) formats to 2 decimal places.
--            ORDER BY avg_salary DESC puts the highest-paid department first.
SELECT
    department            AS department_name,
    ROUND(AVG(salary), 2) AS avg_salary
FROM EMPLOYEES
GROUP BY department
ORDER BY avg_salary DESC;

-- Task B2 (4 pts)
-- Show each course name and its enrollment count, INCLUDING courses with
-- zero enrollments. Order by enrollment count descending.
-- Technique: LEFT JOIN from COURSES (left/driving table) to ENROLLMENTS.
--            Courses with no enrollments still appear with NULL on the right.
--            COUNT(e.enrollment_id) counts only non-NULL values, so
--            un-enrolled courses correctly show 0 rather than being omitted.
--            Including c.course_id in GROUP BY avoids name-collision issues.
SELECT
    c.course_name,
    COUNT(e.enrollment_id)  AS enrollment_count
FROM COURSES     c
LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- Task B3 (4 pts)
-- Using HAVING, list only courses with more than 5 enrollments.
-- Technique: INNER JOIN (courses with 0 enrollments are irrelevant here).
--            GROUP BY course, then HAVING filters the grouped results.
--            HAVING differs from WHERE: WHERE filters individual rows BEFORE
--            grouping; HAVING filters aggregated group results AFTER grouping.
--            Both COUNT expressions must match to satisfy Oracle's rules.
SELECT
    c.course_name,
    COUNT(e.enrollment_id)  AS enrollment_count
FROM COURSES     c
JOIN ENROLLMENTS e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- Task B4 (4 pts)
-- For each student, show full name and average enrollment score.
-- Only include students with at least one non-NULL score. Round to 1 d.p.
-- Technique: WHERE e.score IS NOT NULL removes NULL scores BEFORE grouping,
--            ensuring only meaningful scores contribute to the average.
--            Because we filter to rows with scores, any student with only
--            NULL scores is automatically excluded from the result.
--            s.student_id in GROUP BY prevents name collision if two students
--            share the same first and last name.
SELECT
    s.first_name || ' ' || s.last_name  AS full_name,
    ROUND(AVG(e.score), 1)              AS average_score
FROM STUDENTS    s
JOIN ENROLLMENTS e ON s.student_id = e.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- Task B5 (4 pts)
-- Find highest, lowest, and average GPA across ALL students in one query.
-- Technique: Global aggregation — no GROUP BY, so all 50 rows are treated
--            as a single group. MAX() and MIN() find extremes; AVG() computes
--            the mean. ROUND(AVG(gpa), 2) formats to 2 decimal places.
--            A single SELECT returning three scalar aggregates is exactly
--            what the task requires.
SELECT
    MAX(gpa)           AS highest_gpa,
    MIN(gpa)           AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM STUDENTS;


--------------------------------------------------------------------------------
-- SECTION C: Joins (25 pts)
--------------------------------------------------------------------------------

-- Task C1 (5 pts)
-- List each enrollment: student full name, course name, and grade.
-- Use an INNER JOIN across the three relevant tables.
-- Technique: ENROLLMENTS is the central fact table linking students to courses.
--            JOIN (default INNER) to STUDENTS on student_id resolves names.
--            JOIN to COURSES on course_id resolves course name.
--            Only rows with matches in all three tables are returned.
SELECT
    s.first_name || ' ' || s.last_name  AS student_full_name,
    c.course_name,
    e.grade
FROM ENROLLMENTS e
JOIN STUDENTS    s ON e.student_id = s.student_id
JOIN COURSES     c ON e.course_id  = c.course_id
ORDER BY student_full_name, c.course_name;

-- Task C2 (5 pts)
-- List every course with the budget of the department that offers it.
-- Match on courses.department = departments.department_name.
-- Include courses even if no matching department row is found (budget = NULL).
-- Technique: LEFT JOIN keeps all rows from COURSES (left table) regardless of
--            whether a matching department exists in DEPARTMENTS.
--            The join predicate compares the text department name, not an ID,
--            so any mismatch in spelling/casing will result in NULL budget.
SELECT
    c.course_name,
    c.department         AS course_department,
    d.budget             AS department_budget
FROM COURSES      c
LEFT JOIN DEPARTMENTS d ON c.department = d.department_name
ORDER BY c.course_name;

-- Task C3 (5 pts)
-- Using a self-join on EMPLOYEES, list each employee next to their manager.
-- Show 'No Manager' instead of NULL for employees with no manager_id.
-- Technique: Self LEFT JOIN — 'e' is the employee, 'm' is the same table
--            used as the manager look-up joined on e.manager_id = m.employee_id.
--            LEFT JOIN ensures employees with NULL manager_id still appear.
--            NVL handles the NULL produced when concatenating NULL first/last
--            name (when no manager row matches), replacing it with 'No Manager'.
SELECT
    e.first_name || ' ' || e.last_name          AS employee_name,
    NVL(m.first_name || ' ' || m.last_name,
        'No Manager')                            AS manager_name
FROM EMPLOYEES  e
LEFT JOIN EMPLOYEES m ON e.manager_id = m.employee_id
ORDER BY manager_name, employee_name;

-- Task C4 (5 pts)
-- List all students with NO enrollments at all.
-- Use a JOIN and filter for the missing side — no subquery allowed.
-- Technique: Anti-join pattern using LEFT JOIN:
--            Step 1 – LEFT JOIN from STUDENTS to ENROLLMENTS keeps every
--                     student even if they have no matching enrollment row.
--            Step 2 – WHERE e.student_id IS NULL filters to only those
--                     students for whom no enrollment row was found (i.e.
--                     the RIGHT side of the join is entirely NULL).
--            This is the standard, set-based alternative to NOT IN/NOT EXISTS.
SELECT
    s.student_id,
    s.first_name,
    s.last_name
FROM STUDENTS    s
LEFT JOIN ENROLLMENTS e ON s.student_id = e.student_id
WHERE  e.student_id IS NULL
ORDER BY s.last_name, s.first_name;

-- Task C5 (5 pts): List every department along with the name of its manager (join DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of employees in that department (from EMPLOYEES department matching by name). One row per department.
-- Explanation: Multi-table join connecting DEPARTMENTS to manager EMPLOYEES and staff EMPLOYEES grouped by department.
SELECT 
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES m ON d.manager_id = m.employee_id
LEFT JOIN EMPLOYEES e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;


--------------------------------------------------------------------------------
-- SECTION D: Subqueries (20 pts)
--------------------------------------------------------------------------------

-- Task D1 (5 pts)
-- Using a subquery (NOT a join), list names of students enrolled in
-- "PL/SQL Programming" (course code CS202).
-- Technique: Two-level nested subquery:
--   Innermost: resolves 'CS202' course_code to its numeric course_id.
--   Middle   : retrieves student_ids enrolled in that course_id.
--   Outer    : fetches first/last name from STUDENTS using IN.
--   No JOIN keyword appears anywhere — purely subquery-based filtering.
SELECT
    first_name,
    last_name
FROM STUDENTS
WHERE student_id IN (
    SELECT student_id
    FROM   ENROLLMENTS
    WHERE  course_id = (
        SELECT course_id
        FROM   COURSES
        WHERE  course_code = 'CS202'
    )
)
ORDER BY last_name, first_name;

-- Task D2 (5 pts)
-- Using a CORRELATED subquery, list every course whose average score is
-- above the overall average score across all enrollments.
-- Technique: The outer query iterates each COURSES row (alias c).
--   Left side : correlated subquery computes AVG(score) for enrollments
--               in c.course_id (the e.course_id = c.course_id makes it
--               correlated — it re-executes for each outer row).
--   Right side: uncorrelated scalar subquery computes the global average.
--   Result     : only courses whose per-course avg exceeds the global avg.
SELECT
    c.course_id,
    c.course_name
FROM COURSES c
WHERE (
    SELECT AVG(e.score)
    FROM   ENROLLMENTS e
    WHERE  e.course_id = c.course_id   -- correlated reference to outer row
) > (
    SELECT AVG(score)
    FROM   ENROLLMENTS                 -- global average, computed once
)
ORDER BY c.course_name;

-- Task D3 (5 pts)
-- Find employee(s) with the HIGHEST salary within their own department.
-- Use a correlated subquery.
-- Technique: For each employee row (alias e), the correlated subquery
--            computes MAX(salary) for all employees in the SAME department
--            (WHERE emp.department = e.department is the correlation).
--            The outer WHERE keeps only the employee(s) whose salary exactly
--            equals that maximum. Ties (multiple top earners in a dept) are
--            handled naturally — both employees are returned.
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name  AS employee_name,
    e.department,
    e.salary
FROM EMPLOYEES e
WHERE e.salary = (
    SELECT MAX(emp.salary)
    FROM   EMPLOYEES emp
    WHERE  emp.department = e.department  -- correlated reference
)
ORDER BY e.department, e.salary DESC;

-- Task D4 (5 pts)
-- Using IN with a subquery, list courses that have NEVER had a single enrollment.
-- Technique: The subquery returns the set of distinct course_ids that appear
--            in ENROLLMENTS. NOT IN then filters COURSES to those whose
--            course_id is absent from that set.
--            Important safety: WHERE course_id IS NOT NULL guards against the
--            NOT IN NULL-pitfall (a single NULL in the subquery result would
--            make NOT IN return UNKNOWN for every row, hiding all results).
SELECT
    course_id,
    course_code,
    course_name
FROM COURSES
WHERE course_id NOT IN (
    SELECT DISTINCT course_id
    FROM   ENROLLMENTS
    WHERE  course_id IS NOT NULL   -- exclude NULLs to prevent NOT IN pitfall
)
ORDER BY course_name;


--------------------------------------------------------------------------------
-- SECTION E: Data Definition & Manipulation (15 pts)
--------------------------------------------------------------------------------

-- Task E1 (4 pts)
-- Add a new column advisor_id NUMBER to the STUDENTS table, referencing
-- employees(employee_id) as a foreign key.
-- Technique: ALTER TABLE ... ADD can add both a column and a named constraint
--            in a single statement. The column is nullable (no NOT NULL clause)
--            so the 50 existing rows are not violated — they get NULL advisor_id.
--            The CONSTRAINT name follows fk_<table>_<column> naming convention.
--            REFERENCES EMPLOYEES(employee_id) enforces referential integrity.
ALTER TABLE STUDENTS
    ADD advisor_id NUMBER
    ADD CONSTRAINT fk_students_advisor
        FOREIGN KEY (advisor_id)
        REFERENCES EMPLOYEES(employee_id);

-- Task E2 (4 pts)
-- Raise the salary of every employee in the "Engineering" department by 5%.
-- Technique: UPDATE with arithmetic expression salary * 1.05 (equivalent to
--            adding 5%). The WHERE clause scopes the update to Engineering only.
--            SAVEPOINT is set first; remove ROLLBACK and use COMMIT in production.

-- Preview: see which rows will change and what their new salary will be:
SELECT
    employee_id,
    first_name || ' ' || last_name   AS employee_name,
    salary                           AS current_salary,
    ROUND(salary * 1.05, 2)          AS projected_new_salary
FROM   EMPLOYEES
WHERE  department = 'Engineering';

SAVEPOINT before_salary_update;

UPDATE EMPLOYEES
SET    salary = salary * 1.05
WHERE  department = 'Engineering';

-- Post-update verification:
SELECT
    employee_id,
    first_name || ' ' || last_name   AS employee_name,
    salary                           AS updated_salary
FROM   EMPLOYEES
WHERE  department = 'Engineering';

-- Roll back so repeated test runs produce consistent results:
ROLLBACK TO SAVEPOINT before_salary_update;

-- Task E3 (3 pts): Write a DELETE statement that removes all enrollments with status = 'Active' and a grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent SELECT you used to confirm which rows would be affected.
-- Explanation: Verification SELECT identifies target rows prior to executing DELETE statement.

-- Verification SELECT:
SELECT * 
FROM ENROLLMENTS
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- Execution DELETE:
DELETE FROM ENROLLMENTS
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- Task E4 (4 pts): Create a view called honor_roll that shows the full name, GPA, and enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the single SELECT * FROM honor_roll query that would be used to check it.
-- Explanation: Encapsulates GPA filter logic in reusable database view honor_roll and queries it.

CREATE OR REPLACE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM STUDENTS
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- View verification query:
SELECT * FROM honor_roll;


--------------------------------------------------------------------------------
-- SECTION F: Bonus (up to 5 pts extra credit)
--------------------------------------------------------------------------------

-- Task F1 (Bonus pts)
-- Using DENSE_RANK(), rank students by GPA within each enrollment cohort
-- (each distinct enrollment_date is one cohort).
-- Show: student name, enrollment date, GPA, and rank.
-- Technique: Window function DENSE_RANK() OVER (PARTITION BY ... ORDER BY ...).
--   PARTITION BY enrollment_date : creates a separate ranking window per cohort.
--   ORDER BY gpa DESC            : rank 1 = highest GPA in the cohort.
--   DENSE_RANK vs RANK           : DENSE_RANK gives consecutive ranks with no
--                                  gaps when two students tie (e.g., 1,1,2),
--                                  whereas RANK would give 1,1,3.
--   The outer ORDER BY ensures output is logically grouped by cohort and rank.
SELECT
    first_name || ' ' || last_name  AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    )                               AS gpa_rank
FROM STUDENTS
ORDER BY enrollment_date, gpa_rank, last_name;
