--A1 Grabbing the top-performing students by filtering for a GPA of 3.5 or higher, then ranking them from highest to lowest.
SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;

--A2 Pulling exactly the 4-credit courses from the Computer Science department, keeping the output strictly to the requested columns
SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' AND credits = 4;

--A3 Using a CASE block to classify each student's academic standing into Honors, Good, or Probation based on their GPA brackets.
SELECT first_name, last_name, 
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors' 
           WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good' 
           ELSE 'Probation' 
       END AS standing 
FROM students;

--A4 Filtering for students using the specified email domain who enrolled from January 1, 2024 onwards, sequenced chronologically
SELECT first_name, last_name, enrollment_date 
FROM students 
WHERE email LIKE '%@email.com' 
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD') 
ORDER BY enrollment_date ASC;

--B1 Calculating the average salary per department, rounding it cleanly to two decimal places, and stacking them highest to lowest.
SELECT department, ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

--B2  Counting enrolled students per course. A LEFT JOIN is crucial here to ensure we do not drop courses that currently have zero enrollments
 SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
ORDER BY enrollment_count DESC;

--B3 Filtering the grouped data using HAVING to only return popular courses that cross the threshold of more than 5 enrollments.
SELECT c.course_name, COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
HAVING COUNT(e.student_id) > 5;

--B4 Calculating the average score per student across their classes. The INNER JOIN and WHERE clause ensure we only evaluate students with non-null scores.
SELECT s.first_name || ' ' || s.last_name AS full_name, 
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

--B5 Pulling a global snapshot of the GPA distribution across the entire student body in a single sweep without arbitrary grouping
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

--C1 Stitching together three different tables using inner joins to create a readable transcript view showing who took what and their grade.
SELECT s.first_name || ' ' || s.last_name AS full_name, 
       c.course_name, 
       e.grade
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c ON e.course_id = c.course_id;

--C2 Mapping courses to department budgets. A LEFT JOIN ensures we keep the course in the report even if its department is missing a budget entry
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

--C3 Executing a self-join to map employees to managers. The COALESCE function catches top-level staff and tags them as having 'No Manager'
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

--C4 Hunting down inactive students using a JOIN (not a subquery) and filtering exclusively for ones where the enrollment side comes back completely empty.
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

--C5 Combining department details, the manager's name, and a sub-grouped count of how many staff members belong to that department.
SELECT d.department_name, 
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;

--D1  Finding students in CS202 without using a join by nesting a subquery inside the WHERE clause.
SELECT first_name, last_name 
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

--D2 Using a correlated subquery to dynamically compare each specific course's average score against the global average score.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(score) 
    FROM enrollments e 
    WHERE e.course_id = c.course_id ) > (
    SELECT AVG(score) 
    FROM enrollments
);

--D3 Using a correlated subquery to find top earners by matching an employee's salary to the maximum salary calculated specifically for their own department.
SELECT first_name, last_name, salary, department
FROM employees e1
WHERE salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e1.department = e2.department
);

--D4 Using the NOT IN operator paired with a subquery to identify courses that have never had a single corresponding entry in the enrollments table.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments
    WHERE course_id IS NOT NULL
);
 
--E1 Altering the schema to append a new advisor column, enforcing data integrity with a foreign key constraint linked to the employees table.
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);

--E2 Executing a bulk update to bump the salary of all Engineering department staff by five percent
UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering'; 

--E3 First, running a SELECT to safely preview the rows we are about to destroy, ensuring we only target active enrollments with a C grade and a score below 73.
SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

--Proceeding with the permanent deletion of the previously verified low-performing active enrollments.
DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

--E4 Creating a reusable view to recall top-tier students based on GPA, ordered by GPA descending.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

--  F1 Utilizing a window function to intelligently rank students against their peers within their specific enrollment cohort based on GPA.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER(PARTITION BY enrollment_date ORDER BY gpa DESC) AS rank
FROM students;

