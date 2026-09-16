-- ============================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- ============================================================================

-- A1): List the first name, last name, and email of all students with 
-- a GPA of 3.5 or higher, ordered from highest to lowest GPA.
-- Explanation: SELECT specifies the required columns. WHERE filters for gpa >= 3.5. 
-- ORDER BY gpa DESC sorts the results in descending order to show the highest GPAs first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2): List all courses in the "Computer Science" department that carry 
-- 4 credits, showing course name, course code, and instructor.
-- Explanation: SELECT retrieves the three requested columns. The WHERE clause uses 
-- the AND operator to apply two strict filters: department must equal 'Computer Science' 
-- and credits must equal 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' 
  AND credits = 4;

-- A3): Using CASE, produce a report of every student's name and a new 
-- column 'standing' that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 
-- 3.0 and 3.69, and 'Probation' for anything below 3.0.
-- Explanation: The CASE statement evaluates the 'gpa' column row by row. 
-- The WHEN clauses check the specific ranges and return the corresponding string. 
-- The ELSE clause acts as a catch-all for any GPA below 3.0. The result is aliased as 'standing'.
SELECT first_name, 
       last_name,
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4): List all students whose email domain is email.com and who enrolled 
-- on or after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date.
-- Explanation: WHERE uses the LIKE operator with '%@email.com' to match the domain. 
-- It also uses a date literal (DATE '2024-01-01') to filter for enrollments on or after Jan 1, 2024. 
-- ORDER BY enrollment_date sorts the output chronologically.
SELECT first_name, 
       last_name, 
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- ============================================================================
-- SECTION B: Aggregation and Grouping
-- ============================================================================

-- B1): For each department, show the department name and the average salary 
-- of its employees, rounded to 2 decimal places. Order by average salary descending.
-- Explanation: We use GROUP BY department to aggregate the salary data. 
-- ROUND(AVG(salary), 2) calculates the mean salary and rounds it to 2 decimal places. 
-- ORDER BY avg_salary DESC sorts the final output from the highest to the lowest average.
SELECT department, 
       ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2): Show each course's course name and how many students are enrolled in it 
-- (count of rows in ENROLLMENTS per course_id), including courses with zero enrollments. 
-- Order by enrollment count descending.
-- Explanation: We use a LEFT JOIN from COURSES to ENROLLMENTS. This ensures that ALL 
-- courses are returned, even if they have no matching records in the enrollments table. 
-- COUNT(e.enrollment_id) counts the actual enrollments (which will be 0 for unmatched courses). 
-- We group by course_name and order by the count descending.
SELECT c.course_name, 
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name, c.course_id
ORDER BY enrollment_count DESC;

-- B3): Using HAVING, list only the courses that have more than 5 enrollments.
-- Explanation: We JOIN courses and enrollments and group by the course. 
-- Unlike WHERE (which filters rows before grouping), the HAVING clause filters the 
-- aggregated groups, ensuring we only see courses where the COUNT of enrollments is > 5.
SELECT c.course_name, 
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4): For each student, show their full name and their average score across 
-- all their enrollments, but only include students who have at least one enrollment 
-- with a non-NULL score. Round the average to 1 decimal place.
-- Explanation: We JOIN students and enrollments. The WHERE clause filters out any 
-- enrollment records where the score is NULL. We then GROUP BY the student's ID and name, 
-- and use ROUND(AVG(e.score), 1) to calculate and format the average score.
SELECT s.first_name, 
       s.last_name, 
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5): Find the highest, lowest, and average GPA across all students in a single 
-- query, each in its own labeled column.
-- Explanation: By using aggregate functions (MAX, MIN, AVG) without a GROUP BY clause, 
-- the database calculates these statistics across the entire students table as a single row. 
-- ROUND is applied to the average for cleaner output.
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- ============================================================================
-- SECTION C: Joins
-- ============================================================================

-- C1): List each enrollment as: student full name, course name, and grade. 
-- For all enrollments, using an inner join across the three relevant tables.
-- Explanation: We use INNER JOIN to connect STUDENTS, ENROLLMENTS, and COURSES. 
-- The concatenation operator (||) combines the first and last name into a full name. 
-- INNER JOIN ensures we only see enrollments that have matching records in all three tables.
SELECT s.first_name || ' ' || s.last_name AS student_full_name, 
       c.course_name, 
       e.grade
FROM students s
INNER JOIN enrollments e ON s.student_id = e.student_id
INNER JOIN courses c ON e.course_id = c.course_id;

-- C2): List every course together with the department's budget for the department 
-- that offers it (match on courses.department to departments.department_name). 
-- Include courses even if no matching department budget is found.
-- Explanation: We use a LEFT JOIN from COURSES to DEPARTMENTS. This ensures that ALL 
-- courses are returned, even if the department name doesn't perfectly match a record 
-- in the departments table (which would result in a NULL budget).
SELECT c.course_name, 
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3): Using a self-join on EMPLOYEES, list every employee's name next to their 
-- manager's name. For employees with no manager, show 'No Manager' instead of NULL.
-- Explanation: We join the EMPLOYEES table to itself. 'e' represents the employee, and 
-- 'm' represents the manager. We match e.manager_id to m.employee_id. The NVL function 
-- replaces the NULL manager name with the string 'No Manager' for top-level executives.
SELECT e.first_name || ' ' || e.last_name AS employee_name, 
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4): List all students who have no enrollments at all (use a JOIN and filter 
-- for the missing side; do not use a subquery here).
-- Explanation: We use a LEFT JOIN from STUDENTS to ENROLLMENTS. By filtering for 
-- WHERE e.enrollment_id IS NULL in the WHERE clause, we isolate the students who 
-- did not have a matching record in the enrollments table (the "missing side").
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5): List every department along with the name of its manager (join 
-- DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of employees in 
-- that department (from EMPLOYEES.department matching by name). One row per department.
-- Explanation: We use two LEFT JOINs on the DEPARTMENTS table. The first joins to 
-- EMPLOYEES (aliased as 'm') to get the manager's name. The second joins to EMPLOYEES 
-- (aliased as 'emp') to count all employees in that department. We GROUP BY the 
-- department and manager names to aggregate the employee count correctly.
SELECT d.department_name, 
       m.first_name || ' ' || m.last_name AS manager_name, 
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees emp ON d.department_name = emp.department
GROUP BY d.department_name, m.first_name, m.last_name;

-- ============================================================================
-- SECTION D: Subqueries
-- ============================================================================

-- D1): Using a subquery(not a join), list the names of students who are enrolled in"PL/SQL Programming"(course code CS202).
-- Explanation: We use nested subqueries instead of JOINs. The innermost query finds the course_id for 'CS202'.
-- The middle query finds all student_ids enrolled in that specific course_id.
-- The outer query selects the first and last name of students whose student_id is in that returned list.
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

-- D2) : Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments.
-- Explanation: The outer query selects course names. The correlated subquery in the WHERE clause calculates the average score for the specific course in the current row (e.course_id = c.course_id).
-- This is compared against a separate, independent subquery that calculates the overall average score across the entire enrollments table.
SELECT course_name
FROM courses c
WHERE (
    SELECT AVG(score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3): Find the employee(s) with the highest salary in their own department, using a correlated subquery.
-- Explanation: The outer query looks at each employee (aliased as e1). The correlated subquery finds the maximum salary for all employees (aliased as e2) who work in the same department as the current employee (e2.department = e1.department).
-- We filter the outer query to only show employees whose salary exactly matches that department's maximum salary.
SELECT first_name, last_name, department, salary
FROM employees e1
WHERE salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department = e1.department
);

-- D4): Using IN with a subquery, list the names of courses that have never had a single enrollment.
-- Explanation: We select course names from the courses table. We use NOT IN with a subquery that retrieves all course_ids present in the enrollments table.
-- This effectively filters out any course that appears even once in the enrollments table, leaving only those with zero enrollments.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);

-- ============================================================================
-- SECTION E: Data Definition & Manipulation
-- ============================================================================

-- E1): Add a new column advisor_id NUMBER to the STUDENTS table, 
-- referencing employees(employee_id). Write the ALTER TABLE statement.
-- Explanation: We use ALTER TABLE to modify the existing STUDENTS table structure. 
-- We add the new column 'advisor_id' of type NUMBER and immediately define a 
-- foreign key constraint referencing the employee_id in the EMPLOYEES table.
ALTER TABLE students 
ADD advisor_id NUMBER CONSTRAINT fk_student_advisor REFERENCES employees(employee_id);

-- E2): Write an UPDATE statement that raises the salary of every employee 
-- in the "Engineering" department by 5%.
-- Explanation: The UPDATE statement targets the EMPLOYEES table. The SET clause 
-- multiplies the current salary by 1.05 (which is a 5% increase). The WHERE clause 
-- ensures this change only applies to rows where the department is exactly 'Engineering'.
UPDATE employees 
SET salary = salary * 1.05 
WHERE department = 'Engineering';
COMMIT;

-- E3): Write a DELETE statement that removes all enrollments with status='Active' 
-- and a grade of 'C' and a score below 73. Before writing the DELETE, write the 
-- equivalent SELECT you used to confirm which rows would be affected.
-- Explanation: First, we run a SELECT with the exact same WHERE conditions to safely 
-- preview the rows that will be deleted. Then, we execute the DELETE statement to 
-- permanently remove those specific records from the ENROLLMENTS table.
-- PREVIEW QUERY:
SELECT * FROM enrollments 
WHERE status = 'Active' AND grade = 'C' AND score < 73;

-- DELETE QUERY:
DELETE FROM enrollments 
WHERE status = 'Active' AND grade = 'C' AND score < 73;
COMMIT;

-- E4): Create a view called honor_roll that shows the full name, GPA, and 
-- enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending. 
-- Then write the single SELECT * FROM honor_roll query that would be used to check it.
-- Explanation: CREATE VIEW defines a virtual table based on the result of a SELECT query. 
-- We concatenate the first and last name for the full name, filter for gpa >= 3.7, 
-- and order the results. The final SELECT * verifies the view was created correctly.
CREATE VIEW honor_roll AS 
SELECT first_name || ' ' || last_name AS full_name, 
       gpa, 
       enrollment_date 
FROM students 
WHERE gpa >= 3.7 
ORDER BY gpa DESC;

-- Query to check the view:
SELECT * FROM honor_roll;

-- ============================================================================
-- SECTION F: Bonus (Window Functions)
-- ============================================================================

-- F1 (Bonus 5 pts): Using a window function (RANK()), rank students by GPA within 
-- their own enrollment cohort (group by enrollment_date, treating each distinct date 
-- as a cohort). Show student name, enrollment date, GPA, and rank.
-- Explanation: We use the RANK() window function to assign a rank to each student. 
-- The OVER clause defines how the ranking is calculated. 
-- PARTITION BY enrollment_date groups the students into "cohorts" based on the day they enrolled. 
-- ORDER BY gpa DESC ensures the student with the highest GPA in each cohort gets Rank 1. 
-- We concatenate the first and last name for a clean 'student_name' column.
SELECT first_name || ' ' || last_name AS student_name, 
       enrollment_date, 
       gpa, 
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;