-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Student ID: 28036
-- Student Name: Isimbi Kabera Ghislaine
-- Assignment 1 
-- ============================================================

-- A1: Display students with GPA of 3.5 or higher
SELECT first_name,last_name,email FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
-- A2: Computer Science courses with 4 credits
SELECT course_name,course_code,instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  -- A3: Student academic standing based on GPA
SELECT first_name,last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;
-- A4: Students with email.com domain enrolled from 2024
SELECT first_name,last_name,enrollment_date FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

--B1: Average GPA of students in each department
SELECT department, ROUND(AVG(gpa), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;
--B2: Total number of students enrolled in each course
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c LEFT JOIN 
enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name ORDER BY enrollment_count DESC;
--B3: Courses with more than 5 enrollements
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;
--B4: Average enrollment score for each student
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name
ORDER BY average_score DESC;
--B5: GPA SUMMARY
SELECT MAX(gpa) AS highest_gpa,
        MIN(gpa) AS lowest_gpa,
        ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: Enrollment details
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;
-- C2: Course and department budget
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;
-- C3: Employees and their managers
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;
-- C4: Students with no enrollments
SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;
-- C5: Department manager and employee count
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON d.department_name = e.department
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

-- D1: Students enrolled in PL/SQL Programming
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
-- D2: Courses above the overall average enrollment score
SELECT c.course_name,
       (SELECT AVG(e1.score)
        FROM enrollments e1
        WHERE e1.course_id = c.course_id) AS average_score
FROM courses c
WHERE (SELECT AVG(e2.score)
       FROM enrollments e2
       WHERE e2.course_id = c.course_id)
      > (SELECT AVG(e3.score)
         FROM enrollments e3);
-- D3: Highest-paid employee in each department
SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.department;
-- D4: Courses with no enrollment
SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);

-- E1: Add advisor_id to STUDENTS
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);
-- E2: Increase Engineering salaries by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
-- E3: Delete selected enrollments
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
-- E4: Create honor_roll view
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

-- F1 BONUS: Rank students by GPA within enrollment cohorts
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;

