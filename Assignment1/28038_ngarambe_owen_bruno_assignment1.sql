-- Assignment 1: SQL Mastery - REVIEW DRAFT
-- Student: Ngarambe Owen Bruno | ID: 28038. Connect as LECTURER in XEPDB1.
-- Select one labeled task at a time. Do NOT run this entire file with F5.
-- E1/E4 permanently create coursework objects. E2/E3 roll back by default.
-- No Spring Boot, MySQL, Docker, password or Java operations.


-- A1: Students with GPA at least 3.5
-- Filter with WHERE and sort by GPA descending; return only the three requested columns.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC, last_name, first_name;


-- A2: Four-credit Computer Science courses
-- Combine both conditions with AND.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4
ORDER BY course_code;


-- A3: Student standing
-- Evaluate CASE thresholds from highest to lowest. NULL GPA is explicitly Unclassified.
SELECT first_name || ' ' || last_name AS student_name,
       CASE WHEN gpa >= 3.7 THEN 'Honors'
            WHEN gpa >= 3.0 THEN 'Good'
            WHEN gpa < 3.0 THEN 'Probation'
            ELSE 'Unclassified' END AS standing
FROM students
ORDER BY last_name, first_name;


-- A4: Email domain and enrollment date
-- Extract the domain and apply an ANSI date literal to STUDENTS.enrollment_date.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM students
WHERE LOWER(SUBSTR(email, INSTR(email, '@') + 1)) = 'email.com'
  AND INSTR(email, '@') > 1
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date, last_name, first_name;


-- B1: Average salaries by department
-- Start from departments so departments without employees remain in the result.
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name
ORDER BY average_salary DESC NULLS LAST, d.department_name;


-- B2: Enrollment counts including zero
-- LEFT JOIN courses to enrollments and count the enrollment primary key.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC, c.course_name;


-- B3: Courses with more than five enrollments
-- Use HAVING to filter aggregated enrollment counts.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC, c.course_name;


-- B4: Average scored enrollment per student
-- Group by student identity and retain groups with a non-NULL score.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0
ORDER BY s.last_name, s.first_name;


-- B5: GPA summary
-- Calculate three aggregate functions in one SELECT without grouping.
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;


-- C1: Enrollment details using inner joins
-- Join each enrollment to its student and course by keys.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name, e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
ORDER BY e.enrollment_id;


-- C2: Courses and department budgets
-- Preserve every course with a LEFT JOIN to its department.
SELECT c.course_name, d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department
ORDER BY c.course_name;


-- C3: Employee and manager self-join
-- Use two aliases of EMPLOYEES and a LEFT JOIN for manager lookup.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE WHEN m.employee_id IS NULL THEN 'No Manager'
            ELSE m.first_name || ' ' || m.last_name END AS manager_name
FROM employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id
ORDER BY e.employee_id;


-- C4: Students without enrollments
-- Use the required join-based anti-match pattern.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE e.enrollment_id IS NULL
ORDER BY s.last_name, s.first_name;


-- C5: Department managers and employee counts
-- Join the manager and workforce independently, then group once per department.
SELECT d.department_name,
       CASE WHEN m.employee_id IS NULL THEN 'No Manager'
            ELSE m.first_name || ' ' || m.last_name END AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON m.employee_id = d.manager_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name,
         m.employee_id, m.first_name, m.last_name
ORDER BY d.department_name;


-- D1: Students taking CS202 via subqueries
-- Nest IN subqueries to derive course and student IDs without joins.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id FROM enrollments
    WHERE course_id IN (SELECT course_id FROM courses WHERE course_code = 'CS202')
)
ORDER BY last_name, first_name;


-- D2: Courses above the overall score average
-- Compare a course-correlated average with the overall enrollment average.
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id)
    > (SELECT AVG(score) FROM enrollments)
ORDER BY c.course_name;


-- D3: Highest-paid employees within each department
-- Correlate the maximum salary subquery to the outer employee department.
SELECT e.first_name || ' ' || e.last_name AS employee_name
FROM employees e
WHERE e.salary = (
    SELECT MAX(x.salary) FROM employees x
    WHERE x.department = e.department
       OR (x.department IS NULL AND e.department IS NULL)
)
ORDER BY e.department, e.last_name, e.first_name;


-- D4: Courses never enrolled in, using IN
-- Use IN with a set-difference subquery to identify unused course IDs.
SELECT course_name
FROM courses
WHERE course_id IN (
    SELECT course_id FROM courses
    MINUS
    SELECT course_id FROM enrollments
)
ORDER BY course_name;


-- E1: Student advisor foreign key
-- Add the nullable numeric column with an inline foreign key.
ALTER TABLE students ADD (
    advisor_id NUMBER CONSTRAINT students_advisor_fk REFERENCES employees(employee_id)
);


-- E2: Engineering salary increase
-- Multiply Engineering salaries by 1.05; use a savepoint for a reversible demonstration.
SAVEPOINT before_e2;
-- Raise only Engineering salaries by five percent.
UPDATE employees SET salary = salary * 1.05
WHERE department = 'Engineering';
-- Inspect the changed values before undoing this practice run.
SELECT first_name, last_name, salary FROM employees
WHERE department = 'Engineering' ORDER BY employee_id;
-- Practice protection: retain the original salaries after verification.
ROLLBACK TO before_e2;


-- E3: Preview and delete selected enrollments
-- Preview with SELECT before deleting rows using the identical predicate.
SELECT enrollment_id, student_id, course_id, status, grade, score
FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73
ORDER BY enrollment_id;
-- Keep this demonstration reversible.
SAVEPOINT before_e3;
-- Use exactly the same conditions as the preview SELECT.
DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
-- Verify that no qualifying rows remain within this transaction.
SELECT COUNT(*) AS remaining_matches FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;
-- Restore the coursework rows after observing the deletion.
ROLLBACK TO before_e3;


-- E4: Honor roll view
-- Store the honors filter and requested descending GPA order in a view.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
-- Required verification query from the assignment.
SELECT * FROM honor_roll;


-- F1: GPA rank within enrollment cohort
-- Partition by the stored enrollment date and rank GPA descending within each cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date, gpa,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date ORDER BY gpa DESC NULLS LAST
       ) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank, last_name, first_name;
