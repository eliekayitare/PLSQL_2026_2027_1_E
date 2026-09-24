--SECTION A.

-- A1: List first name, last name, and email of students with GPA >= 3.5, sorted by GPA descending
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: List Computer Science courses that have 4 credits,
-- showing the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

  
  -- A3: Classify each student based on GPA.

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: List students whose email uses the email.com domain
-- and whose enrollment date is on or after January 1, 2024.

SELECT first_name,
       last_name,
       email,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


--SECTION B

-- B1: Calculate the average employee salary for each department,
-- rounded to two decimal places and ordered from highest to lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


-- B2: Count the number of enrollments for each course,
-- including courses with zero enrollments.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3: Display courses that have more than 5 enrollments.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


-- B4: Display each student's full name and average score,
-- including only students who have at least one non-null score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY full_name;


-- B4: Display each student's full name and average score,
-- including only students who have at least one non-null score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY full_name;



-- B5: Display the maximum, minimum, and average GPA of all students.

SELECT MAX(gpa) AS maximum_gpa,
       MIN(gpa) AS minimum_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


--SECTION C 
 
 -- C1: Display every enrollment with the student's full name,
-- course name, and grade.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id;


    -- C2: Display every course together with the budget of its department,
-- including courses that do not have a matching department.

SELECT c.course_name,
       c.course_code,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


    -- C3: Display each employee and the name of their manager.
-- Employees without a manager should show 'No Manager'.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


    -- C4: Display students who have no enrollment records.

SELECT s.first_name,
       s.last_name,
       s.email
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: Display every department with its manager name
-- and the number of employees in the department.

SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.department_name = e.department
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

--SECTION D

-- D1: Display students who are enrolled in PL/SQL Programming.
-- Use a subquery to find the course ID.

SELECT first_name,
       last_name,
       email
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_name = 'PL/SQL Programming'
    )
);


-- D2: Display courses whose average enrollment score
-- is greater than the overall average enrollment score.

SELECT c.course_name,
       (
           SELECT ROUND(AVG(e1.score), 2)
           FROM enrollments e1
           WHERE e1.course_id = c.course_id
       ) AS course_average
FROM courses c
WHERE (
    SELECT AVG(e2.score)
    FROM enrollments e2
    WHERE e2.course_id = c.course_id
) > (
    SELECT AVG(e3.score)
    FROM enrollments e3
);


-- D3: Display employees whose salary is the highest
-- within their own department.

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4: Display courses that have never appeared
-- in the enrollments table.

SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


--SECTION E

-- E1: Add an advisor_id column to STUDENTS
-- and create a foreign key referencing EMPLOYEES.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2: Increase the salary of every Engineering employee by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: First identify active C students with scores below 73
-- before deleting them.

SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.status,
       e.score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE s.status = 'Active'
  AND e.grade = 'C'
  AND e.score < 73;


-- Delete the enrollments identified by the confirmation query above.

DELETE FROM enrollments e
WHERE e.grade = 'C'
    AND e.score < 73
    AND e.student_id IN (
            SELECT s.student_id
            FROM students s
            WHERE s.status = 'Active'
    );


  -- E4: Create a view containing students with GPA of 3.7 or higher,
-- including their full name, GPA, and enrollment date.

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;


--SECTION F


-- F1: Rank students by GPA within each enrollment-date cohort.

SELECT first_name,
       last_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS dense_gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;


