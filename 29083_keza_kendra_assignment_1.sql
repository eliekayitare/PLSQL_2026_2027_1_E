
-- A1. List first name, last name, and email of all students
-- with a GPA of 3.5 or higher, ordered from highest to lowest GPA.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2. List all Computer Science courses that carry 4 credits,
-- showing course name, course code, and instructor.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3. Using CASE, show each student's full name and a standing
-- column: 'Honors' (GPA >= 3.7), 'Good' (3.0-3.69), 'Probation' (< 3.0).
SELECT first_name || ' ' || last_name AS full_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4. List students whose email domain is email.com and who
-- enrolled on or after 1-JAN-2024 (using STUDENTS.enrollment_date),
-- showing name and enrollment date, sorted by enrollment date.
SELECT first_name || ' ' || last_name AS full_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= TO_DATE('01-JAN-2024', 'DD-MON-YYYY')
ORDER BY enrollment_date;



-- B1. For each department, show department name and average
-- employee salary, rounded to 2 decimals, ordered descending.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2. For each course, show course name and number of enrolled
-- students, including courses with zero enrollments.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3. Using HAVING, list only courses with more than 5 enrollments.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4. For each student, show full name and average score across
-- enrollments, only for students with at least one non-NULL score.
-- AVG() ignores NULLs on its own; HAVING removes students whose
-- every score is NULL (AVG would return NULL for them).
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.first_name, s.last_name
HAVING AVG(e.score) IS NOT NULL;

-- B5. Find the highest, lowest, and average GPA across all
-- students in a single query, each in its own labeled column.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;



-- C1. List each enrollment as student full name, course name,
-- and grade, using an inner join across the three tables.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2. List every course together with its department's budget
-- (courses.department matched to departments.department_name).
-- LEFT JOIN keeps courses even when no matching budget is found.
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3. Self-join on EMPLOYEES: list each employee's name next to
-- their manager's name; 'No Manager' when there is none.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4. List all students who have no enrollments at all, using a
-- JOIN and filtering for the missing side (no subquery).
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5. List every department with its manager's name and the
-- number of employees in that department. One row per department.
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;



-- D1. Using a subquery (not a join), list students enrolled in
-- "PL/SQL Programming" (course code CS202).
SELECT first_name, last_name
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

-- D2. Using a correlated subquery, list every course whose average
-- enrollment score is above the overall average score.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3. Find the employee(s) with the highest salary in their own
-- department, using a correlated subquery.
SELECT first_name, last_name, department, salary
FROM employees e1
WHERE salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department = e1.department
);

-- D4. Using IN with a subquery, list courses that have never had
-- a single enrollment.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);



-- E1. Add advisor_id column to STUDENTS, referencing employees.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2. Raise the salary of every Engineering employee by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3. Confirm which rows would be deleted (status = 'Active',
-- grade = 'C', score below 73), then delete them.
SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E4. Create a view honor_roll (full name, GPA, enrollment date)
-- for students with GPA >= 3.7, ordered by GPA descending.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Check the view
SELECT * FROM honor_roll;



-- F1. Rank students by GPA within their enrollment-date cohort
-- using RANK().
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;