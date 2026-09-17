--------------------------------------------------------
-- Assignment 1: SQL Mastery
-- Student: Bintou Adam Abakar (ID: 28878)
--------------------------------------------------------

-- A1: High-GPA Students
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Computer Science Courses
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4;

-- A3: Academic Standing Report
SELECT first_name || ' ' || last_name AS full_name,
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Recent Email Domain Enrollments
SELECT first_name || ' ' || last_name AS full_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;

-- B1: Department Average Salary
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Course Enrollment Count
SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: High Enrollment Courses
SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5;

-- B4: Average Score per Student
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name, 
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: GPA Summary Statistics
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: Full Student Course Registrations
SELECT s.first_name || ' ' || s.last_name AS student_name, 
       c.course_name, 
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2: Department Budgets for Courses
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Employee Manager Hierarchy
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: Unenrolled Students
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: Department Manager and Staffing
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;

-- D1: Students in CS202
SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);

-- D2: Courses Above Average Score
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

-- D3: Highest Paid Department Employees
SELECT e.first_name || ' ' || e.last_name AS full_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);

-- D4: Courses with Zero Enrollments
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);

-- E1: Add Advisor Reference Column
ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Salary Increase for Engineering
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Remove Invalid Low Scores
DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- E4: Create Honor Roll View
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- F1: Dense Rank Student GPA by Enrollment Cohort
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;