-- ============================================
-- PL&SQL ASSIGNMENT 1
-- Buregeya Teta Samuella - 28288
-- ============================================

-- ===== SECTION A:  =====

-- A1: Students with GPA 3.5+ highest to lowest
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Computer Science courses with 4 credits
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Student standing classification using CASE
SELECT first_name, last_name,
  CASE
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 THEN 'Good'
    ELSE 'Probation'
  END AS standing
FROM students;

-- A4: Students with email.com domain enrolled on/after 1-Jan-2024
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ===== SECTION B: =====

-- B1: Average salary per department rounded to 2 decimals
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Enrollment count per course including zero-enrollment courses
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than 5 enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Average score per student only non-NULL scores
SELECT s.first_name, s.last_name, ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;

-- B5: Highest, lowest and average GPA in one query
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ===== SECTION C: Joins =====

-- C1: Each enrollment as student name, course name, grade using inner join
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2: Courses with their department's budget
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Self-join: employee name next to manager name ('No Manager' if none)
SELECT e.employee_id, e.first_name || ' ' || e.last_name AS employee_name,
       CASE WHEN m.employee_id IS NULL THEN 'No Manager'
            ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id
ORDER BY e.employee_id;

-- C4: Students with no enrollments at all (JOIN, not subquery)
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: Each department with manager name and employee count
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;

-- ===== SECTION D: =====

-- D1: Students enrolled in PL/SQL Programming using subquery
SELECT first_name, last_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    JOIN courses c ON e.course_id = c.course_id
    WHERE c.course_code = 'CS202'
);

-- D2: Courses whose average score is above the overall average (correlated subquery)
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score) FROM enrollments
);

-- D3: Employees with highest salary in their own department (correlated subquery)
SELECT first_name, last_name, department, salary
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);

-- D4: Courses that have never had an enrollment, using IN with subquery
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id FROM enrollments
);

-- ===== SECTION E: =====

-- E1: Add advisor_id column to STUDENTS, referencing employees
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Raise salary of Engineering employees by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3a: Check which rows would be deleted 
SELECT *
FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- E3b: Delete those rows
DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- E4: Create honor_roll view, GPA >= 3.7 in descending order
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Check the view
SELECT * FROM honor_roll;