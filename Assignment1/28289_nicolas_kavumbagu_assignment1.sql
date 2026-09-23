-- A1: Students with GPA >= 3.5, ordered highest to lowest GPA
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Computer Science courses with 4 credits — course name, code, instructor
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Student standing based on GPA using CASE
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Students with email.com domain, enrolled on/after 1-JAN-2024, sorted by enrollment date
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: Average salary per department, rounded to 2 decimals, highest first
SELECT department AS department_name,
       ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Enrollment count per course, including courses with zero enrollments
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than 5 enrollments, using HAVING
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Average score per student, only students with at least one non-null score
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) >= 1;

-- B5: Highest, lowest, and average GPA across all students
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: Enrollment details via inner join across students, enrollments, courses
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2: Every course with its department's budget (courses kept even without a budget match)
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Self-join on employees to show each employee next to their manager
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: Students with no enrollments at all (join + filter for missing side)
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: Each department, its manager's name, and its employee count
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       (SELECT COUNT(*) FROM employees e WHERE e.department = d.department_name) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id;

-- D1: Students enrolled in PL/SQL Programming (CS202), using a subquery (not a join)
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id FROM enrollments
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);

-- D2: Courses whose average enrollment score beats the overall average, correlated subquery
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id)
      > (SELECT AVG(score) FROM enrollments);

-- D3: Employee(s) earning the top salary within their own department, correlated subquery
SELECT e1.first_name || ' ' || e1.last_name AS employee_name,
       e1.department,
       e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary) FROM employees e2 WHERE e2.department = e1.department
);

-- D4: Courses that have never had an enrollment, using IN with a subquery
SELECT course_name
FROM courses
WHERE course_id NOT IN (SELECT course_id FROM enrollments WHERE course_id IS NOT NULL);

-- E1: Add advisor_id column to STUDENTS, referencing EMPLOYEES
ALTER TABLE students
ADD (advisor_id NUMBER REFERENCES employees(employee_id));

-- E2: Give every Engineering employee a 5% raise
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3a: SELECT to confirm which enrollments would be deleted (Active, grade C, score < 73)
SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E3b: DELETE those same rows
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E4a: Create honor_roll view for students with GPA >= 3.7, highest first
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4b: Check the view
SELECT * FROM honor_roll;

-- F1 (Bonus): Rank students by GPA within their enrollment-date cohort
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;