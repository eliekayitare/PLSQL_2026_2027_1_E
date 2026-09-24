SECTION A:
-- A1: List students whose GPA is 3.5 or higher,
-- showing their first name, last name, and email,
-- ordered from highest GPA to lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

A2.-- A2: List Computer Science courses that carry 4 credits,
-- showing the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
A3.-- A3: Classify every student according to GPA using CASE.
-- GPA 3.7 or higher is Honors, 3.0 to 3.69 is Good,
-- and anything below 3.0 is Probation.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

A4.-- A4: List students whose email uses the email.com domain
-- and whose enrollment date is on or after January 1, 2024.
-- The enrollment date comes from STUDENTS.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

SECTION B:

B1.-- B1: Calculate the average salary for each department,
-- rounded to two decimal places, and order departments
-- from the highest average salary to the lowest.

SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

B2.-- B2: Count the number of enrollments for every course.
-- LEFT JOIN is used so courses with zero enrollments are included.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

B3.-- B3: Use HAVING to display only courses
-- that have more than five enrollments.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

B4.-- B4: Calculate each student's average enrollment score.
-- Students must have at least one non-NULL score.
-- The result is rounded to one decimal place.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

B5.-- B5: Calculate the maximum, minimum, and average GPA
-- for all students.

SELECT MAX(gpa) AS maximum_gpa,
       MIN(gpa) AS minimum_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

SECTION C:
-- C1: Display every enrollment with the student's full name,
-- course name, and grade using an inner join across
-- STUDENTS, ENROLLMENTS, and COURSES.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
     ON e.student_id = s.student_id
JOIN courses c
     ON e.course_id = c.course_id;
     
C2.-- C2: Display every course together with the budget
-- of its department. LEFT JOIN keeps courses even
-- when there is no matching department.

SELECT c.course_name,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;

C3.-- C3: Use a self-join on EMPLOYEES to display each
-- employee beside their manager. Employees without
-- managers are shown as 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;

C4.-- C4: Find students who have no enrollments.
-- A LEFT JOIN is used and rows with no matching
-- enrollment are selected.

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
C5.-- C5: Display every department, its manager's name,
-- and the number of employees belonging to that department.

SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_id,
         d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_id;

SECTION D:
D1.-- D1: Use subqueries, rather than joins, to find the names
-- of students enrolled in PL/SQL Programming (CS202).

SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN
(
    SELECT student_id
    FROM enrollments
    WHERE course_id =
    (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
);
 D2.-- D2: Use a correlated subquery to find courses whose
-- average enrollment score is higher than the overall
-- average score across all enrollments.

SELECT c.course_name
FROM courses c
WHERE
(
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
)
>
(
    SELECT AVG(score)
    FROM enrollments
);

D3.-- D3: Use a correlated subquery to find employees whose
-- salary is the highest salary within their own department.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary =
(
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);
D4.-- D4: Use IN with a subquery to find courses
-- that have never had an enrollment.

SELECT course_name
FROM courses
WHERE course_id IN
(
    SELECT c.course_id
    FROM courses c

    MINUS

    SELECT e.course_id
    FROM enrollments e
);
SECTION E
-- E1: Add an advisor_id column to STUDENTS and create
-- a foreign key referencing EMPLOYEES.employee_id.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2: Increase the salary of every employee
-- in the Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- E3: First identify all Active enrollments with
-- grade C and score below 73 before deleting them.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
-- E3: Delete the Active enrollments with grade C
-- and score below 73 after verification.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;

-- E4: Create the HONOR_ROLL view containing students
-- with GPA of 3.7 or above.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

-- E4: Display the honor roll to verify the view.

SELECT *
FROM honor_roll
ORDER BY gpa DESC;

SECTION F:
-- F1 BONUS: Rank students by GPA within each enrollment
-- date cohort using the RANK window function.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;


