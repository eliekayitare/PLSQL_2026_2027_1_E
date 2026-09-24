

-- A1
SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER  BY gpa DESC;

-- A2
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;

-- A3
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM   students;

-- A4
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM   students
WHERE  LOWER(email) LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER  BY enrollment_date;



-- B1
SELECT department,
       ROUND(AVG(salary), 2) AS avg_salary
FROM   employees
GROUP  BY department
ORDER  BY avg_salary DESC;

-- B2 
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM   courses c
LEFT   JOIN enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
ORDER  BY enrollment_count DESC;

-- B3
SELECT c.course_name,
       COUNT(*) AS enrollment_count
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
HAVING COUNT(*) > 5;

-- B4
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1)             AS avg_score
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name;

-- B5
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM   students;



-- C1
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM   enrollments e
INNER  JOIN students s ON s.student_id = e.student_id
INNER  JOIN courses  c ON c.course_id  = e.course_id;

-- C2
SELECT c.course_name,
       d.budget AS department_budget
FROM   courses c
LEFT   JOIN departments d ON c.department = d.department_name;

-- C3 
SELECT emp.first_name || ' ' || emp.last_name AS employee_name,
       NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name
FROM   employees emp
LEFT   JOIN employees mgr ON emp.manager_id = mgr.employee_id;

-- C4 
SELECT s.*
FROM   students s
LEFT   JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.student_id IS NULL;

-- C5 
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(emp.employee_id)             AS employee_count
FROM   departments d
LEFT   JOIN employees m   ON m.employee_id  = d.manager_id
LEFT   JOIN employees emp ON emp.department = d.department_name
GROUP  BY d.department_name, m.first_name, m.last_name;



-- D1 
SELECT first_name || ' ' || last_name AS student_name
FROM   students
WHERE  student_id IN (SELECT student_id
                      FROM   enrollments
                      WHERE  course_id IN (SELECT course_id
                                           FROM   courses
                                           WHERE  course_code = 'CS202'));

-- D2 
SELECT c.course_name
FROM   courses c
WHERE  (SELECT AVG(e.score)
        FROM   enrollments e
        WHERE  e.course_id = c.course_id)
       > (SELECT AVG(score) FROM enrollments);

-- D3 
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM   employees e
WHERE  e.salary = (SELECT MAX(e2.salary)
                   FROM   employees e2
                   WHERE  e2.department = e.department);

-- D4 
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (SELECT course_id
                         FROM   enrollments
                         WHERE  course_id IS NOT NULL);



-- E1
ALTER TABLE students
  ADD advisor_id NUMBER
      CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);

-- E2
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';

-- E3a:
SELECT *
FROM   enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;

-- E3b: 
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;

-- E4
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER  BY gpa DESC;

SELECT * FROM honor_roll;



-- F1
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM   students;