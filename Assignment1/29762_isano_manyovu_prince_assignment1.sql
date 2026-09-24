-- A1: 
SELECT first_name, last_name, email -- - SELECT: Specifies the exact columns required (first_name, last_name, email)
FROM students
WHERE gpa >= 3.5-- - WHERE: Shows the rows to include only students whose GPA is 3.5 or greater.
ORDER BY gpa DESC;-- - ORDER BY gpa DESC: Sorts the filtered results in descending order (highest GPA to lowest).

-- A2: 
SELECT course_name, course_code, instructor
FROM courses                                    -- - FROM: Queries the courses table.
WHERE department = 'Computer Science'
  AND credits = 4;
  
  -- A3 
SELECT first_name, -- - SELECT: Retrieves the student's first and last name (or you can concatenate them if preferred).
       last_name, 
       gpa,
       CASE -- - CASE expression: Evaluates the GPA value sequentially and assigns the appropriate standing label ('Honors', 'Good', or 'Probation').
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4
SELECT first_name, -- - SELECT: Retrieves the student's name (first and last) and enrollment_date.
       last_name, 
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'     -- - WHERE: Filters for email addresses ending in '@email.com' using the LIKE operator, 
  AND enrollment_date >= DATE '2024-01-01'     -- AND checks that enrollment_date is on or after January 1, 2024 using the DATE literal.
ORDER BY enrollment_date ASC;     -- - ORDER BY: Sorts the resulting records chronologically by enrollment_date.


--B1
SELECT d.department_name, -- - SELECT: Retrieves the department name and calculates the average salary.

       ROUND(AVG(e.salary), 2) AS avg_salary      -- - ROUND(..., 2): Formats the average salary to 2 decimal places.

FROM departments d
JOIN employees e ON d.department_name = e.department   -- - JOIN: Connects departments and employees by matching department names (`department_name` to `department`).

GROUP BY d.department_name   -- - GROUP BY: Groups the results by department name.

ORDER BY avg_salary DESC;     -- - ORDER BY: Sorts the final aggregated list from highest to lowest average salary.

-- B2  

SELECT c.course_name,   -- - SELECT: Retrieves the course name and counts the number of enrollments for each course.

       COUNT(e.enrollment_id) AS enrollment_count  -- - COUNT(e.enrollment_id): Counts only the non-null enrollment records per course.

FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id  -- - LEFT JOIN: Ensures that all courses are included in the result, even those with zero enrollments.

GROUP BY c.course_id, c.course_name   -- - GROUP BY: Groups the data by course ID and course name so we can aggregate per course.

ORDER BY enrollment_count DESC;  -- - ORDER BY: Sorts the final results from the highest enrollment count to the lowest.
-- B3 

SELECT c.course_name,  -- - SELECT: Retrieves the course name and calculates the total enrollment count.

       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id  -- - LEFT JOIN: Links courses with the enrollments table to include all courses.
GROUP BY c.course_id, c.course_name    -- - GROUP BY: Groups the results by course ID and name so the aggregate function can calculate totals per course
HAVING COUNT(e.enrollment_id) > 5   -- - HAVING: Filters the grouped results to retain only courses where the enrollment count strictly exceeds 5
ORDER BY enrollment_count DESC;  -- - ORDER BY: Optionally orders the output to make it easy to verify the counts

-- B4 
SELECT s.first_name || ' ' || s.last_name AS full_name, -- - SELECT: Combines the student's first and last name into a full name using concatenation (`||`) 
--           and calculates the average score.
       ROUND(AVG(e.score), 1) AS avg_score        -- - ROUND(..., 1): Rounds the resulting average score to 1 decimal place[cite: 1].
FROM students s
JOIN enrollments e ON s.student_id = e.student_id       -- - JOIN: Connects the students table to the enrollments table using student_id.

GROUP BY s.student_id, s.first_name, s.last_name         -- - GROUP BY: Groups the rows by student ID and name so the aggregate function can run per student.

HAVING AVG(e.score) IS NOT NULL                   -- - HAVING: Filters the grouped results to ensure we only include students where at least one  --           score is non-NULL (since `AVG()` automatically ignores NULLs, we can check `COUNT(score) > 0` or simply let the join/filter handle it; however, checking `AVG(score) IS NOT NULL` ensures they have valid scores)[cite: 1].


ORDER BY avg_score DESC;        -- - ORDER BY avg_score DESC: Sorts the final output from the highest average score to the lowest.


-- B5 
--
-- - No GROUP BY: Since we need the global statistics across the entire table, a single row is returned without grouping.

SELECT   --SELECT: Specifies the exact output required
       MAX(gpa) AS highest_gpa,-- Points to the maximum gpa in the students table.

       MIN(gpa) AS lowest_gpa,--  Points to the minimum gpa in the students table
       AVG(gpa) AS average_gpa -- Finds the average gpa
FROM students;

-- C1 

SELECT s.first_name || ' ' || s.last_name AS student_full_name,  -- - SELECT: Retrieves the student's full name (using string concatenation `||`), the course name, and the grade.

       c.course_name,
       e.grade
FROM enrollments e      -- - FROM: Starts from the enrollments table as the central linking point.

JOIN students s ON e.student_id = s.student_id    -- - INNER JOIN: Connects the students table (`e.student_id = s.student_id`) and the courses table (`e.course_id = c.course_id`) 
--               to match each enrollment record with its corresponding student and course details

JOIN courses c ON e.course_id = c.course_id;

-- C2 


SELECT c.course_name,    -- - SELECT: Retrieves the course name, the department name from the courses table, and the budget from the departments table.

       c.department AS course_department, 
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;    -- - LEFT JOIN: Ensures that all courses are listed in the output, even if a course references a department name 
--              that has no matching budget record in the departments table
-- - ON clause: Explicitly matches `courses.department` to `departments.department_name` as specified.

-- C3 


SELECT e.first_name || ' ' || e.last_name AS employee_name,   -- - SELECT: Combines employee first and last names. Uses NVL() to display 'No Manager' 
--           if the manager's name evaluates to NULL.
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;      -- - LEFT JOIN: Self-joins the `employees` table (aliased as `e` for employee and `m` for manager) 
--              on `e.manager_id = m.employee_id` so employees without a manager are not excluded.

-- C4 


SELECT s.student_id,      -- - SELECT: Retrieves the student's ID and full name.

       s.first_name || ' ' || s.last_name AS full_name
FROM students s      
LEFT JOIN enrollments e ON s.student_id = e.student_id         -- - LEFT JOIN: Joins `students` with `enrollments` on `student_id` to include all students, 
--              even those without any enrollment records.
WHERE e.student_id IS NULL;  - - WHERE: Filters for rows where `e.student_id IS NULL`, returning only students who 
--          have no matching records in the enrollments table.

-- C5 

SELECT d.department_name,      -- - SELECT: Displays department name, manager's full name (or 'No Manager' via NVL), and staff count.

       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id      -- - LEFT JOIN (Manager): Joins `departments.manager_id` to `employees.employee_id` (aliased as `m`).

LEFT JOIN employees e ON d.department_name = e.department      -- - LEFT JOIN (Department Staff): Joins `departments.department_name` to `employees.department` (aliased as `e`).

GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;    -- - GROUP BY: Aggregates records to display one row per department with the calculated employee count.


-- D1 

SELECT first_name,   -- - SELECT: Retrieves the first and last names from the students table[cite: 1].
       last_name
FROM students
WHERE student_id IN (     -- - WHERE IN: Uses a subquery to find `student_id` values from enrollments where the `course_id` --             matches the course ID retrieved from the courses table for "PL/SQL Programming".

    SELECT student_id
    FROM enrollments
    WHERE course_id IN (
        SELECT course_id 
        FROM courses 
        WHERE course_name = 'PL/SQL Programming'
    )
);

-- D2 


SELECT c.course_name    -- - SELECT: Retrieves the course names from the courses table
FROM courses c
WHERE (
    SELECT AVG(e.score)   --Correlated Subquery: Calculates the average score for each specific course (`c.course_id`) and compares it 
    FROM enrollments e         --to the global average score of all enrollments combined
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3 
SELECT first_name,  -- - SELECT: Retrieves employee details from the employees table

       last_name, 
       department, 
       salary
FROM employees e       
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department    -- - WHERE: Filters employees whose individual salary matches that department maximum
  -- - Correlated Subquery: Finds the maximum salary within the same department (`department = e.department`).
);

-- D4 

SELECT course_name      -- - SELECT: Retrieves the course names from the courses table

FROM courses
WHERE course_id NOT IN (     -- - WHERE NOT IN: Uses a subquery with the `IN` operator to exclude any course whose `course_id` 
--               appears in the enrollments table
    SELECT course_id
    FROM enrollments
);

-- E1 
                                         
ALTER TABLE students    -- - ALTER TABLE: Modifies the existing `students` table structure.
ADD advisor_id NUMBER REFERENCES employees(employee_id);    -- - ADD: Introduces the new `advisor_id` column of type `NUMBER`.
                                                             -- - REFERENCES: Establishes a foreign key constraint linking `advisor_id` to `employee_id` in the `employees` table.
-- E2 


UPDATE employees   -- - UPDATE: Modifies the `employees` table.
SET salary = salary * 1.05      -- - SET: Increases the current salary by multiplying it by 1.05 (a 5% raise).

WHERE department = 'Engineering';       -- - WHERE: Restricts the update strictly to employees belonging to the "Engineering" department.

-- E3 

-- 1. Preview query to confirm affected rows:
SELECT *    -- - SELECT (Verification): Previews the rows that match the criteria before deletion.

FROM enrollments 
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- 2. Actual DELETE statement:
DELETE FROM enrollments        -- - DELETE: Removes the exact same filtered rows from the `enrollments` table.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS student_rank
FROM students;

WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;     
 
 
  --E4
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;
--F1
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS student_rank
FROM students;