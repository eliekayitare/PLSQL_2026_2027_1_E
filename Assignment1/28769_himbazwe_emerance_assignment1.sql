-- A1: List students with GPA of 3.5 or higher, ordered from highest to lowest GPA

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
-- A2: List Computer Science courses that have 4 credits

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;
-- A3: Assign a standing to each student based on their GPA

SELECT first_name, last_name, gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
-- A4: List students with an email.com address who enrolled on or after January 1, 2024

SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
-- B1: Calculate the average employee salary for each department

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;
-- B2: Count the number of enrollments for each course, including courses with zero enrollments

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;
-- B3: List courses that have more than 5 enrollments

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;
-- B4: Calculate each student's average enrollment score, excluding students with no scored enrollment

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;
-- B5: Find the highest, lowest, and average GPA of all students

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;
-- C1: Join students, enrollments, and courses to display each student's course and grade

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
    -- C2: Join courses to departments to show each course and its department budget

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
    -- C3: Self-join employees to display each employee together with their manager

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
    -- C4: Find students who do not have any enrollment records

SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
-- C5: Show each department, its manager, and the number of employees in that department

SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.manager_id = e.employee_id
LEFT JOIN employees emp
    ON d.department_name = emp.department
GROUP BY d.department_name, e.first_name, e.last_name;
-- D1: Find students enrolled in PL/SQL Programming using a subquery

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
-- D2: Find courses whose average enrollment score is above the overall average score

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);
-- D3: Find employees who have the highest salary in their own department

SELECT first_name, last_name, department, salary
FROM employees e
WHERE salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);
-- D4: Find courses that have never appeared in the enrollments table using IN with a subquery

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);
-- E1: Confirm that advisor_id was added to STUDENTS
SELECT column_name, data_type
FROM user_tab_columns
WHERE table_name = 'STUDENTS'
AND column_name = 'ADVISOR_ID';

-- E1: Confirm that the advisor foreign key exists
SELECT constraint_name, constraint_type
FROM user_constraints
WHERE table_name = 'STUDENTS'
AND constraint_name = 'FK_STUDENTS_ADVISOR';
-- E2: Increase the salary of every employee in the Engineering department by 5%

-- Check the current salaries before the update
SELECT first_name, last_name, department, salary
FROM employees
WHERE department = 'Engineering';

-- Increase Engineering salaries by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- Check the salaries after the update
SELECT first_name, last_name, department, salary
FROM employees
WHERE department = 'Engineering';
-- E3: Delete enrollments that are Active, have grade C, and score below 73

-- First, check the enrollments that meet all the conditions
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Delete the matching enrollments
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Confirm that the matching enrollments were deleted
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  -- E4: Create a view showing students with GPA of 3.7 or higher

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Display the students in the honor_roll view
SELECT *
FROM honor_roll
ORDER BY gpa DESC;
-- F1: Rank students by GPA within each enrollment-date cohort

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;