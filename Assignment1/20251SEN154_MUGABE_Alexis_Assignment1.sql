                                        --NAMES:         MUGABE Alexis
                                        --STUDENT ID:    20251SEN154
                                        -- COURSE:       INSY 8311  Database Development with PL/SQL
                                        -- INSTITUTION:  Adventist University of Central Africa (AUCA)
                                        -- ASSIGNMENT:   Assignment 1: SQL Mastery
                                        -- SCHEMA:       STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS (XEPDB1)
-- ---------------------------------------------------------------------------------------------------------------------------------------------------


--                       SECTION A: Filtering, Sorting, and Expressions.
-- --------------------------------------------------------------------------------------

--              Task A1
-------------------------------------


-- List the first name, last name, and email of all students with a GPA of 3.5 or higher, ordered from highest to lowest GPA.

-- The WHERE clause filters rows where GPA >= 3.5. ORDER BY gpa DESC sorts results in descending order.

SELECT first_name,last_name,email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


--                Task A2
-----------------------------------------


--List all courses in the "Computer Science" department that carry 4 credits, showing course name, course code, and instructor.

--Multiple condition filtering using AND to restrict department to 'Computer Science' and credits to exactly 4.

SELECT course_name,course_code,instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;


--                 Task A3 
-----------------------------------------


-- Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA >= 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0.

-- The CASE expression evaluates sequentially: students with GPA >= 3.7 get 'Honors', those with GPA >= 3.0 get 'Good', and remaining get 'Probation'.

SELECT first_name || ' ' || last_name AS student_name,
    CASE 
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
    END AS standing
FROM students;


--                 Task A4:
---------------------------------------


--List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date. (Use enrollment_date from STUDENTS, not ENROLLMENTS.)

--Uses LIKE '%@email.com' for domain pattern matching and ANSI DATE literal DATE '2024-01-01' to filter enrollment dates, ordered chronologically.

SELECT first_name || ' ' || last_name AS student_name,enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;



--                          SECTION B: Aggregation and Grouping
-------------------------------------------------------------------------------------------

--                  Task B1:
-----------------------------------------------


-- For each department, show the department name and the average salary of its employees, rounded to 2 decimal places. Order by average salary descending.

-- Aggregates salaries by department using AVG() nested inside ROUND(..., 2). Filters out unassigned departments and orders descending.

SELECT department,ROUND(AVG(salary), 2) AS avg_salary
FROM employees
WHERE department IS NOT NULL
GROUP BY department
ORDER BY avg_salary DESC;


--                   Task B2 
--------------------------------------------------


-- Show each course's course name and how many students are enrolled in it (count of rows in ENROLLMENTS per course_id), including courses with zero enrollments. Order by enrollment count descending.

-- A LEFT OUTER JOIN ensures courses without enrollments remain in the output. COUNT(e.enrollment_id) correctly counts matched records (yielding 0 for empty courses).
SELECT c.course_name,COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT OUTER JOIN enrollments e 
  ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


--                    Task B3
----------------------------------------------------


--Using HAVING, list only the courses that have more than 5 enrollments.

--An INNER JOIN pairs courses with their enrollments, and HAVING COUNT(...) > 5 filters aggregated groups that strictly exceed 5 registered students.
SELECT c.course_name,COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
INNER JOIN enrollments e 
  ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


--                     Task B4
-----------------------------------------------------


--For each student, show their full name and their average score across all their enrollments, but only include students who have at least one enrollment with a non-NULL score. Round the average to 1 decimal place.

--The WHERE clause e.score IS NOT NULL excludes unrecorded or null grades before calculating ROUND(AVG(e.score), 1).

SELECT s.first_name || ' ' || s.last_name AS student_name,ROUND(AVG(e.score), 1) AS avg_score
FROM students s
INNER JOIN enrollments e 
  ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY avg_score DESC;


--                     Task B5
----------------------------------------------------


--Find the highest, lowest, and average GPA across all students in a single query, ach in its own labeled column.

--Single-row aggregate execution utilizing MAX(gpa), MIN(gpa), and ROUND(AVG(gpa), 2).

SELECT MAX(gpa) AS highest_gpa,MIN(gpa) AS lowest_gpa,ROUND(AVG(gpa), 2) AS average_gpa
FROM students;



--                                      SECTION C: Joins 
-------------------------------------------------------------------------------------------

--                  Task C1
------------------------------------------------


-- List each enrollment as: student full name, course name, and grade. For all enrollments, using an inner join across the three relevant tables.

-- Joins enrollments to students via student_id and to courses via course_id.


SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c  ON e.course_id = c.course_id;


--                     Task C2
---------------------------------------------------


-- List every course together with the department's budget for the department that offers it (match on courses.department to departments.department_name). Include courses even if no matching department budget is found.

--LEFT OUTER JOIN from courses to departments preserves courses even if the department has no matching record or budget in departments.

SELECT c.course_name, c.department, d.budget
FROM courses c
LEFT OUTER JOIN departments d 
  ON c.department = d.department_name;


--                      Task C3
---------------------------------------------------


-- Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. For employees with no manager, show 'No Manager' instead of NULL.

-- Self-join aliasing emp for employee and mgr for manager on emp.manager_id = mgr.employee_id. LEFT OUTER JOIN ensures employees without managers are included, formatted with NVL().

SELECT emp.first_name || ' ' || emp.last_name AS employee_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name
FROM employees emp
LEFT OUTER JOIN employees mgr 
  ON emp.manager_id = mgr.employee_id
ORDER BY employee_name;


--                      Task C4
----------------------------------------------------


-- List all students who have no enrollments at all (use a JOIN and filter for the missing side; do not use a subquery here).

-- Anti-join pattern using LEFT JOIN between students and enrollments, filtering with WHERE e.enrollment_id IS NULL to isolate non-enrolled students.

SELECT s.first_name || ' ' || s.last_name AS student_name, s.student_id, s.email
FROM students s
LEFT OUTER JOIN enrollments e 
  ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;


--                      Task C5
---------------------------------------------------


-- List every department along with the name of its manager (join DEPARTMENTS.manager_id  to EMPLOYEES.employee_id), and the number of employees in that department (from EMPLOYEES.department matching by name). One row per department.

-- Connects DEPARTMENTS to EMPLOYEES twice: mgr for department manager details, and emp to aggregate total departmental staff count via COUNT(emp.employee_id).

SELECT d.department_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name,  COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT OUTER JOIN employees mgr 
  ON d.manager_id = mgr.employee_id
LEFT OUTER JOIN employees emp 
  ON d.department_name = emp.department
GROUP BY d.department_id, d.department_name, mgr.first_name, mgr.last_name
ORDER BY d.department_name;



--                              SECTION D: Subqueries 
-------------------------------------------------------------------------------------------

--                      Task D1
-------------------------------------------------


--Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202).

--Nested subquery retrieves course_id of 'CS202', identifies corresponding student_id values in enrollments, and selects student names.

SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    WHERE e.course_id = (
        SELECT c.course_id
        FROM courses c
        WHERE c.course_code = 'CS202'
    )
);


--                      Task D2
-------------------------------------------------


-- Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments.

--The correlated subquery computes AVG(e.score) for course c.course_id and compares it against the uncorrelated scalar subquery of overall average score.

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
    WHERE score IS NOT NULL
);


--                      Task D3
-----------------------------------------------


-- Find the employee(s) with the highest salary in their own department, using a correlated subquery (i.e., the employee's salary equals the max salary among employees in the same department).

-- Explanation: For each employee e1, the correlated subquery calculates MAX(salary) of employees sharing the exact department e1.department.

SELECT e1.first_name || ' ' || e1.last_name AS employee_name,e1.department,e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e1.department
)
ORDER BY e1.department;


--                      Task D4
-------------------------------------------------


--Using IN with a subquery, list the names of courses that have never had a single enrollment.

--Filters courses whose course_id NOT IN the set of course_ids present in enrollments. Defensively filters NULLs to maintain SQL ternary logic correctness.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);



--                      SECTION E: Data Definition & Manipulation 
-------------------------------------------------------------------------------------------

--                      Task E1
-----------------------------------------------


-- Add a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id). Write the ALTER TABLE statement (do not just describe it).

-- Adds column advisor_id with foreign key constraint referencing employees(employee_id).

ALTER TABLE students 
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_students_advisor 
        FOREIGN KEY (advisor_id) 
        REFERENCES employees(employee_id)
);


--                      Task E2
-------------------------------------------------


--Write an UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%.

--Multiplies existing salary by 1.05 for employees in Engineering, followed by COMMIT.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;


--                       Task E3 
---------------------------------------------------


--Write a DELETE statement that removes all enrollments with status = 'Active' and a grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent SELECT you used to confirm which rows would be affected (include both in your submission).

--Part 1 selects target records to audit before execution; Part 2 executes deletion followed by COMMIT.

--  SELECT Confirmation:
SELECT enrollment_id, student_id, course_id, grade, score, status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

--  DELETE Execution:
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;


--                          Task E4 
--------------------------------------------------------


-- Create a view called honor_roll that shows the full name, GPA, and enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the single SELECT * FROM honor_roll query that would be used to check it.

-- Creates or replaces the view honor_roll with requested columns and GPA threshold filter.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Verification query:
SELECT * FROM honor_roll;



--                          SECTION F: Bonus
-------------------------------------------------------------------------------------------

--                          Task F1
----------------------------------------------------------


--Using a window function (RANK() or DENSE_RANK()), rank students by GPA within their own enrollment cohort (group by enrollment_date, treating each distinct date as a cohort). Show student name, enrollment date, GPA, and rank.

--DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) ranks students within each cohort grouped by their enrollment date.

SELECT first_name || ' ' || last_name AS student_name,enrollment_date,gpa,DENSE_RANK() OVER (
           PARTITION BY enrollment_date 
           ORDER BY gpa DESC
       ) AS cohort_gpa_rank
FROM students
ORDER BY enrollment_date ASC, cohort_gpa_rank ASC;