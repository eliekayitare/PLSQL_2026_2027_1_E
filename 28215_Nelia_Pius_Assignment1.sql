       -- SECTION A: FILTERING, SORTING, AND EXPRESSIONS

-- A1. List first name, last name, and email of students with GPA 3.5 or higher, ordered from highest to lowest GPA.
SELECT first_name,last_name,email FROM students WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2. List Computer Science courses carrying 4 credits,showing course name, course code, and instructor.
SELECT course_name,course_code,instructor FROM courses
WHERE department = 'Computer Science' AND credits = 4;
  
  -- A3. Use CASE to classify every student as Honors, Good,or Probation based on GPA.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4. List students whose email domain is email.com and who enrolled on or after 1-JAN-2024.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date FROM students WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date;


             -- SECTION B: AGGREGATION AND GROUPING

-- B1. Show each department and its average employee salary,rounded to 2 decimal places, highest average first.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2. Show each course and the number of students enrolled,including courses with zero enrollments.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
  ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3. List only courses having more than 5 enrollments,using HAVING.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5;

-- B4. Show each student's full name and average score,including only students with at least one non-NULL score.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
  ON e.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

-- B5. Find the highest, lowest, and average GPA across all students.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


          -- SECTION C: JOINS

-- C1. List every enrollment with student full name,course name, and grade using inner joins.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
  ON e.student_id = s.student_id
INNER JOIN courses c
  ON e.course_id = c.course_id;

-- C2. List every course with the budget of the department that offers it, including courses with no matching department.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
  ON c.department = d.department_name;
  
  -- C3. Use a self-join to show every employee and their manager.Employees without a manager should display 'No Manager'.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
  ON e.manager_id = m.employee_id;

-- C4. List students who have no enrollments using a JOIN and filtering for the missing side.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
  ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5. List every department with its manager and the number of employees in that department.
SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
  ON d.manager_id = e.employee_id
LEFT JOIN employees emp
  ON emp.department = d.department_name
GROUP BY d.department_name,
         e.first_name,
         e.last_name;
         
         
         -- SECTION D: SUBQUERIES
         
-- D1. Using subqueries, list students enrolled in PL/SQL Programming (course code CS202).
SELECT first_name || ' ' || last_name AS student_name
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
         
-- D2. Using a correlated subquery, list courses whose average enrollment score is above the overall average score.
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

-- D3. Using a correlated subquery, find employees whose salary is the highest within their own department.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.salary,
       e.department
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4. Using IN with a subquery, list courses that have never had an enrollment.
SELECT course_name
FROM courses
WHERE course_id IN (
    SELECT c.course_id
    FROM courses c
    MINUS
    SELECT e.course_id
    FROM enrollments e
);

  
         -- SECTION E: DATA DEFINITION AND MANIPULATION
         
-- E1. Add advisor_id to STUDENTS and create a foreign key referencing EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id); 

-- E2. Increase the salary of every Engineering employee by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- E3. First, select the enrollments that will be deleted: active status, grade C, and score below 73.
SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- E3. Delete the confirmed matching enrollments.
DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

COMMIT;

-- E4. Create the HONOR_ROLL view containing students with GPA 3.7 or above, ordered by GPA descending.
CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name,gpa,enrollment_date
FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;

-- E4. Check the HONOR_ROLL view.
SELECT * FROM honor_roll;


                -- SECTION F: BONUS
                
-- F1. Rank students by GPA within their enrollment-date cohort using the RANK() window function.
SELECT first_name || ' ' || last_name AS student_name,enrollment_date,gpa,RANK() OVER (PARTITION BY enrollment_date
ORDER BY gpa DESC) AS rank FROM students ORDER BY enrollment_date, 
  rank;                