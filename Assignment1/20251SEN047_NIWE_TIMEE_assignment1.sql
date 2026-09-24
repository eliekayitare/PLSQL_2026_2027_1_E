-- A1: Select students whose GPA is 3.5 or higher.
-- The result is sorted from the highest GPA to the lowest GPA.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
-- A2: Select Computer Science courses that have exactly 4 credits.
-- Display the course name, course code, and instructor.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  -- A3: Assign each student a standing based on their GPA.
-- Honors: GPA 3.7 or higher, Good: GPA 3.0 to 3.69, Probation: below 3.0.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
-- A4: Find students whose email uses the email.com domain
-- and whose enrollment date is January 1, 2024 or later.
SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
-- B1: Calculate the average salary for each department.
-- The average salary is rounded to two decimal places.
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Count how many students are enrolled in each course.
-- LEFT JOIN ensures courses with zero enrollments are also displayed.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Find courses that have more than 5 enrollments.
-- HAVING is used to filter the grouped results.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Calculate each student's average score.
-- Only students with at least one non-NULL score are included.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: Find the highest, lowest, and average GPA among all students.
SELECT MAX(gpa) AS maximum_gpa,
       MIN(gpa) AS minimum_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: Display each student's name, the course they are enrolled in,
-- and their grade using the Students, Enrollments, and Courses tables.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id;

    -- C2: Display every course together with the budget of its department.
-- LEFT JOIN keeps courses even when no matching department exists.
SELECT c.course_name,
       d.department_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;

    -- C4: Find students who have never enrolled in any course.
-- LEFT JOIN keeps all students, then we select those with no matching enrollment.
SELECT s.first_name,
       s.last_name,
       s.email
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: Display each department, its manager, and the number of employees.
-- LEFT JOIN ensures every department is included, even if it has no employees.
SELECT d.department_name,
       NVL(e.first_name || ' ' || e.last_name, 'No Manager') AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.manager_id = e.employee_id
LEFT JOIN employees emp
    ON d.department_name = emp.department
GROUP BY d.department_id,
         d.department_name,
         e.first_name,
         e.last_name;

         -- D1: Find students enrolled in PL/SQL Programming (CS202).
-- A subquery is used to find the course ID instead of joining the courses table.
SELECT first_name,
       last_name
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

-- D2: Find courses whose average enrollment score is higher
-- than the average score across all enrollments.
-- A correlated subquery calculates the average score for each course.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
);

-- D3: Find employees who have the highest salary in their own department.
-- The correlated subquery compares each employee's salary
-- with the maximum salary in that employee's department.
SELECT first_name,
       last_name,
       department,
       salary
FROM employees e
WHERE salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: Find courses that have never had an enrollment.
-- IN with a subquery is used to identify course IDs that have enrollments.
SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);

-- E1: Add an advisor_id column to the students table.
-- The column references employee_id in the employees table.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Increase the salary of every Engineering employee by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Display enrollments that meet the conditions for deletion.
-- This SELECT allows us to verify the records before deleting them.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

  -- E3: Delete active enrollments with grade C and score below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

  -- E4: Create a view containing students with a GPA of 3.7 or higher.
-- The view stores the student's full name, GPA, and enrollment date.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;
-- E4: Display the honor roll students from highest to lowest GPA.
SELECT *
FROM honor_roll
ORDER BY gpa DESC;

-- F1: Rank students by GPA within each enrollment_date cohort.
-- Students with the same enrollment date are ranked together.
-- DENSE_RANK assigns the same rank when students have the same GPA.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;
