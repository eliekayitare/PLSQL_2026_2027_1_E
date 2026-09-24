-- A1: Display students who have a GPA of 3.5 or higher,
-- showing their first name, last name, and email,
-- ordered from the highest GPA to the lowest.

select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;



-- A2: Display courses from the Computer Science department
-- that have 4 credits.

SELECT course_name, course_id, instructor
FROM courses
WHERE department = 'Computer Science'  AND credits = 4;



-- A3: Use CASE to classify each student based on their GPA
-- as Honors, Good, or Probation.

SELECT first_name || ' ' || last_name AS full_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;



-- A4: Display students whose email ends with email.com
-- and whose enrollment date is on or after January 1, 2024,
-- sorted by enrollment date.

SELECT first_name || ' ' || last_name AS name,
       enrollment_date
FROM students
WHERE email LIKE '%email.com'
  AND enrollment_date >= '01-JAN-2024'
ORDER BY enrollment_date ASC;



-- B1: Average salary by department

SELECT d.department_name,
       ROUND(AVG(salary), 2) AS avg_salary
FROM departments d
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY d.department_name
ORDER BY avg_salary DESC;



-- B2: Count enrollments for each course

SELECT c.course_name, COUNT(e.course_id) AS total_students
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY total_students DESC;



-- B3: Show courses with more than 5 enrollments

SELECT c.course_name, COUNT(e.course_id) AS total_students
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.course_id) > 5
ORDER BY total_students DESC;



-- B4: Average score for each student

SELECT FIRST_NAME || ' ' || LAST_NAME AS full_name, ROUND(AVG(E.SCORE), 1) AS avg_score
FROM students s
INNER JOIN enrollments e ON s.student_id = e.student_id
GROUP BY FIRST_NAME || ' ' || LAST_NAME;



-- B5: Show the highest, lowest, and average GPA

SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa,ROUND(AVG(gpa), 2) AS avg_gpa
FROM students;



-- C1: Show each enrollment with student, course, and grade

SELECT s.first_name || ' ' || s.last_name AS full_name, c.course_name,e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;



-- C2: Show each course and its department budget

SELECT c.course_name,d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;



-- C3: Show employees and their managers

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;



-- C4: Show students with no enrollments

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;



-- C5: Show each department, manager, and employee count

SELECT d.department_name,m.first_name || ' ' || m.last_name AS manager_name,COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;



-- D1: Find students enrolled in PL/SQL Programming

SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    JOIN courses c ON e.course_id = c.course_id
    WHERE c.course_name = 'PL/SQL Programming'
);



-- D2: Find courses with above-average scores

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id) > (
    SELECT AVG(score)
    FROM enrollments
);



-- D3: Find the highest-paid employee in each department

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);



-- D4: Find courses with no enrollments

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);



-- E1: Add advisor ID and foreign key to students

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);



-- E2: Increase Engineering employee salaries by 5%

UPDATE employees
SET salary = salary + (salary * 0.05)
WHERE department = 'Engineering';



-- E3: Check active enrollments with grade C and score below 73

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3: Delete the matching active enrollments

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;



  -- E4: Create a view for students on the honor roll

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Display the honor roll

SELECT *
FROM honor_roll;



-- F1: Rank students by GPA within each enrollment-date cohort

SELECT first_name || ' ' || last_name AS full_name,enrollment_date,gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;