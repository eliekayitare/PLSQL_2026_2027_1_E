-- A1: List first name, last name, and email of all students with a GPA of 3.5 or higher, ordered from highest to lowest GPA
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;
-- A2: List all courses in the "Computer Science" department that carry 4 credits, showing course name, course code, and instructor
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;
-- A3: Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA >= 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0
SELECT first_name|| ' ' || last_name as full_name,
CASE
 WHEN gpa >= 3.7 THEN 'Honors'
 WHEN gpa >= 3.0 and gpa < 3.69 THEN 'Good'
  ELSE 'Probation'
    END AS standing
FROM students;
-- A4: List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date (using enrollment_date from STUDENTS)
SELECT first_name|| ' ' || last_name as full_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
-- B1: For each department, show the department name and the average salary of its employees, rounded to 2 decimal places, ordered by average salary descending
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;
-- B2: Show each course's course name and how many students are enrolled in it (count of ENROLLMENTS rows per course_id), including courses with zero enrollments, ordered by enrollment count descending
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;
-- B3: Using HAVING, list only the courses that have more than 5 enrollments
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;
-- B4: For each student, show full name and average score across enrollments, only including students with at least one non-NULL score, rounded to 1 decimal place
SELECT s.first_name || ' ' || s.last_name AS full_name,
ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0
ORDER BY avg_score DESC;
-- B5: Find the highest, lowest, and average GPA across all students in a single query, each labeled
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa,  ROUND(AVG(gpa), 2) AS average_gpa
FROM students;
-- C1: List each enrollment as student full name, course name, and grade, using an inner join across students, enrollments, and courses
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;
-- C2: List every course with its department's budget (matched on courses.department = departments.department_name), including courses with no matching department budget
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;
-- C3: Using a self-join on EMPLOYEES, list every employee's name next to their manager's name, showing 'No Manager' for employees with no manager
SELECT e.first_name || ' ' || e.last_name AS employee_name,  CASE
WHEN m.employee_id IS NULL THEN 'No Manager'
ELSE m.first_name || ' ' || m.last_name
 END AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
-- C4: List all students who have no enrollments at all, using a JOIN and filtering for the missing side (no subquery)
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;
-- C5: List every department with its manager's name and employee count, one row per department
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees emp ON emp.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;
-- D1: Using a subquery, list the names of students enrolled in "PL/SQL Programming" (course code CS202)
SELECT first_name, last_name
FROM students
WHERE student_id IN (SELECT student_id  FROM enrollments
 WHERE course_id = (SELECT course_id FROM courses  
 WHERE course_code = 'CS202'));
 -- D2: Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments
SELECT c.course_name FROM courses c
WHERE (SELECT AVG(e.score)FROM enrollments e
WHERE e.course_id = c.course_id) > (SELECT AVG(score)
FROM enrollments);
-- D3: Find the employee(s) with the highest salary in their own department, using a correlated subquery
SELECT e.first_name, e.last_name, e.salary, e.department
FROM employees e WHERE e.salary = (
SELECT MAX(e2.salary)FROM employees e2
WHERE e2.department = e.department);
-- D4: Using IN with a subquery, list the names of courses that have never had a single enrollment
SELECT course_name FROM courses
WHERE course_id NOT IN (SELECT course_id
FROM enrollments);
-- E1: Add a new column advisor_id NUMBER to STUDENTS, referencing employees(employee_id)
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);
-- E2: Write an UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';
-- E3: Preview which rows will be deleted (status = 'Active', grade = 'C', score < 73)
SELECT *
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;

-- E3: Delete all enrollments matching the same conditions
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
-- E4: Create a view honor_roll showing full name, GPA, and enrollment date for students with GPA >= 3.7, ordered by GPA descending
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date      
FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
SELECT * FROM honor_roll;
-- F1: Using RANK(), rank students by GPA within their own enrollment cohort (grouped by enrollment_date)
SELECT first_name || ' ' || last_name AS student_name,enrollment_date,  gpa,
RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;

    




    

