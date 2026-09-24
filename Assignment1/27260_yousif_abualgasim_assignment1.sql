

SELECT COUNT(*) FROM students;
-- A1: List students with GPA 3.5 or higher, ordered from highest to lowest GPA.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;



-- A2: List Computer Science courses that carry 4 credits.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  
  
  
  -- A3: Classify each student's academic standing based on GPA using CASE.
SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;



-- A4: List students with email.com and enrollment dates on or after January 1, 2024.
SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;



-- B1: Calculate the average salary for each department and order departments by average salary.
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;



-- B2: Count students enrolled in each course, including courses with zero enrollments.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;



-- B3: List courses that have more than 5 enrollments using HAVING.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5
ORDER BY enrollment_count DESC;



-- B4: Calculate the average score for each student who has at least one non-NULL score.
SELECT s.first_name,
       s.last_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name
ORDER BY average_score DESC;



-- B5: Show the highest, lowest, and average GPA in one query.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;



-- C1: Display each enrollment with the student's full name, course name, and grade.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
    ON e.student_id = s.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
    
    
    
    -- C2: Display every course with its department budget, including courses without a matching department.
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
    
    
    
-- C3: Display each employee with their manager's name using a self-join.
-- Employees without a manager should display 'No Manager'.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
    
    
    
    -- C4: Find all students who have no enrollments using a LEFT JOIN and a NULL filter.
SELECT s.first_name,
       s.last_name,
       s.email
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;



-- C5: Display each department, its manager, and the number of employees in that department.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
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



-- D1: Find students enrolled in PL/SQL Programming (CS202) using a subquery.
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
        WHERE course_code = 'CS202'
    )
);




-- D2: Find courses whose average score is higher than the overall average score.
-- A correlated subquery calculates the average score for each course.
SELECT c.course_name,
       ROUND(
           (SELECT AVG(e.score)
            FROM enrollments e
            WHERE e.course_id = c.course_id),
           2
       ) AS course_average_score
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id)
      >
      (SELECT AVG(score)
       FROM enrollments
       WHERE score IS NOT NULL);
       
       
       
-- D3: Find employees who have the highest salary within their own department.
-- A correlated subquery compares each employee's salary with the maximum salary in their department.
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




-- D4: Find course names that have never been enrolled in using IN with a subquery.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);



-- E1: Add advisor_id to STUDENTS and create a foreign key referencing EMPLOYEES.
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);



-- E2: Increase the salary of all Engineering employees by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';



-- E3: Preview the enrollments that meet all deletion conditions before deleting them.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  
  -- E3: Delete active enrollments with grade C and score below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  
  
  -- E4: Create the honor_roll view for students with GPA 3.7 or higher.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Display the students listed in the honor_roll view.
SELECT *
FROM honor_roll;



-- F1 Bonus: Rank students by GPA within each enrollment date cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;


COMMIT;