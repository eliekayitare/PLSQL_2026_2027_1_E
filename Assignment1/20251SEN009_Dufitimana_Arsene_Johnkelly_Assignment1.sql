/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course: INSY 8311 – Database Development with PL/SQL
   Assignment 1: SQL Mastery
   
   Student ID   : 20251SEN009
   Student Name : Dufitimana Arsene Johnkelly
   Branch Name  : 20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment1
   Target DB    : Oracle Database (XEPDB1)
========================================================================================= */


-- =========================================================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- =========================================================================================

/* 
 * Task A1:
 * Requirement: List the first name, last name, and email of all students with a GPA of 3.5 
 *              or higher, ordered from highest to lowest GPA.
 * Logic:
 * - Table: STUDENTS
 * - Filter: WHERE gpa >= 3.5 restricts output to high-achieving students.
 * - Sort: ORDER BY gpa DESC sorts the result set in descending order (highest GPA first).
 * - Projection: Only first_name, last_name, and email are selected as required.
 */
SELECT 
    first_name, 
    last_name, 
    email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


/* 
 * Task A2:
 * Requirement: List all courses in the "Computer Science" department that carry 4 credits, 
 *              showing course name, course code, and instructor.
 * Logic:
 * - Table: COURSES
 * - Filter: WHERE department = 'Computer Science' AND credits = 4 enforces both criteria.
 * - Projection: course_name, course_code, and instructor.
 */
SELECT 
    course_name, 
    course_code, 
    instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


/* 
 * Task A3:
 * Requirement: Using CASE, produce a report of every student's name and a new column 
 *              'standing' that shows 'Honors' for GPA >= 3.7, 'Good' for GPA between 
 *              3.0 and 3.69, and 'Probation' for anything below 3.0.
 * Logic:
 * - Table: STUDENTS
 * - Expression: Evaluated sequentially using a conditional CASE expression:
 *     1. WHEN gpa >= 3.7 THEN 'Honors'
 *     2. WHEN gpa >= 3.0 THEN 'Good' (covers 3.0 to 3.69 because >= 3.7 is caught first)
 *     3. ELSE 'Probation' (covers all GPAs strictly below 3.0)
 * - Projection: Concatenated student name (first_name || ' ' || last_name) and standing.
 */
SELECT 
    first_name || ' ' || last_name AS student_name,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


/* 
 * Task A4:
 * Requirement: List all students whose email domain is email.com and who enrolled on or 
 *              after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date.
 *              (Use enrollment_date from STUDENTS, not ENROLLMENTS.)
 * Logic:
 * - Table: STUDENTS (using students.enrollment_date as explicitly instructed)
 * - Filter 1: email LIKE '%@email.com' pattern-matches addresses with domain email.com.
 * - Filter 2: enrollment_date >= DATE '2024-01-01' (ANSI standard date literal for NLS independence).
 * - Sort: ORDER BY enrollment_date ASC ensures chronological ordering.
 * - Projection: student_name (concatenated) and enrollment_date.
 */
SELECT 
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


-- =========================================================================================
-- SECTION B: Aggregation and Grouping
-- =========================================================================================

/* 
 * Task B1:
 * Requirement: For each department, show the department name and the average salary of 
 *              its employees, rounded to 2 decimal places. Order by average salary descending.
 * Logic:
 * - Table: EMPLOYEES
 * - Aggregation: AVG(salary) calculates average salary per department group.
 * - Rounding: ROUND(..., 2) rounds to 2 decimal places.
 * - Grouping: GROUP BY department.
 * - Sorting: ORDER BY avg_salary DESC sorts highest average salary first.
 */
SELECT 
    department,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


/* 
 * Task B2:
 * Requirement: Show each course's course name and how many students are enrolled in it 
 *              (count of rows in ENROLLMENTS per course_id), including courses with zero 
 *              enrollments. Order by enrollment count descending.
 * Logic:
 * - Tables: COURSES c LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id
 * - Join Type: LEFT JOIN ensures courses with 0 enrollments are retained in the output.
 * - Aggregation: COUNT(e.course_id) counts only non-null matched enrollment rows (returns 0 for unmatched courses).
 * - Grouping: GROUP BY c.course_id, c.course_name.
 * - Sorting: ORDER BY student_count DESC.
 */
SELECT 
    c.course_name,
    COUNT(e.course_id) AS student_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY student_count DESC;


/* 
 * Task B3:
 * Requirement: Using HAVING, list only the courses that have more than 5 enrollments.
 * Logic:
 * - Tables: COURSES c JOIN ENROLLMENTS e ON c.course_id = e.course_id
 * - Aggregation: COUNT(e.enrollment_id) counts total enrollments per course.
 * - Grouping: GROUP BY c.course_id, c.course_name.
 * - Filter: HAVING COUNT(e.enrollment_id) > 5 filters aggregated groups to strictly > 5.
 */
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;


/* 
 * Task B4:
 * Requirement: For each student, show their full name and their average score across all 
 *              their enrollments, but only include students who have at least one enrollment 
 *              with a non-NULL score. Round the average to 1 decimal place.
 * Logic:
 * - Tables: STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id
 * - Filter: WHERE e.score IS NOT NULL filters out enrollments without scores before aggregation.
 * - Aggregation: ROUND(AVG(e.score), 1) computes average score rounded to 1 decimal place.
 * - Grouping: GROUP BY s.student_id, s.first_name, s.last_name.
 */
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


/* 
 * Task B5:
 * Requirement: Find the highest, lowest, and average GPA across all students in a single 
 *              query, each in its own labeled column.
 * Logic:
 * - Table: STUDENTS
 * - Aggregation: MAX(gpa), MIN(gpa), and ROUND(AVG(gpa), 2) in a single summary row.
 * - Aliasing: highest_gpa, lowest_gpa, and average_gpa.
 */
SELECT 
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- =========================================================================================
-- SECTION C: Joins
-- =========================================================================================

/* 
 * Task C1:
 * Requirement: List each enrollment as: student full name, course name, and grade. 
 *              For all enrollments, using an inner join across the three relevant tables.
 * Logic:
 * - Tables: STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id 
 *                     JOIN COURSES c ON e.course_id = c.course_id
 * - Join Type: 3-table INNER JOIN matching student records with enrollment and course data.
 * - Projection: student_name, course_name, and grade.
 */
SELECT 
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id;


/* 
 * Task C2:
 * Requirement: List every course together with the department's budget for the department 
 *              that offers it (match on courses.department to departments.department_name). 
 *              Include courses even if no matching department budget is found.
 * Logic:
 * - Tables: COURSES c LEFT JOIN DEPARTMENTS d ON c.department = d.department_name
 * - Join Type: LEFT JOIN ensures all courses appear even if no matching department budget is found.
 * - Projection: course_name, department, and budget.
 */
SELECT 
    c.course_name,
    c.department,
    d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


/* 
 * Task C3:
 * Requirement: Using a self-join on EMPLOYEES, list every employee's name next to their 
 *              manager's name. For employees with no manager, show 'No Manager' instead of NULL.
 * Logic:
 * - Tables: EMPLOYEES e LEFT JOIN EMPLOYEES m ON e.manager_id = m.employee_id
 * - Join Type: Self-join with LEFT JOIN so top-level managers without a manager are not excluded.
 * - Null Handling: NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') handles nulls.
 * - Projection: employee_name and manager_name.
 */
SELECT 
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


/* 
 * Task C4:
 * Requirement: List all students who have no enrollments at all (use a JOIN and filter for 
 *              the missing side; do not use a subquery here).
 * Logic:
 * - Tables: STUDENTS s LEFT JOIN ENROLLMENTS e ON s.student_id = e.student_id
 * - Join Type: Anti-join pattern using LEFT JOIN combined with WHERE e.student_id IS NULL.
 * - Constraint: Subqueries strictly avoided as specified by instructions.
 * - Projection: student_id and student_name.
 */
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


/* 
 * Task C5:
 * Requirement: List every department along with the name of its manager (join 
 *              DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of 
 *              employees in that department (from EMPLOYEES.department matching by name). 
 *              One row per department.
 * Logic:
 * - Tables: DEPARTMENTS d LEFT JOIN EMPLOYEES m ON d.manager_id = m.employee_id
 *                         LEFT JOIN EMPLOYEES e ON d.department_name = e.department
 * - Grouping: GROUP BY d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name.
 * - Aggregation: COUNT(e.employee_id) counts employees per department.
 * - Projection: department_name, manager_name, employee_count.
 */
SELECT 
    d.department_name,
    NVL2(m.employee_id, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name;


-- =========================================================================================
-- SECTION D: Subqueries
-- =========================================================================================

/* 
 * Task D1:
 * Requirement: Using a subquery (not a join), list the names of students who are enrolled 
 *              in "PL/SQL Programming" (course code CS202).
 * Logic:
 * - Table: STUDENTS
 * - Constraint: Joins are strictly forbidden.
 * - Nested Subqueries:
 *     Level 1: Find course_id from COURSES where course_code = 'CS202'.
 *     Level 2: Find student_ids from ENROLLMENTS matching that course_id.
 *     Outer: Select student names matching those student_ids.
 */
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


/* 
 * Task D2:
 * Requirement: Using a correlated subquery, list every course whose average enrollment score 
 *              is above the overall average score across all enrollments.
 * Logic:
 * - Table: COURSES c
 * - Correlated Subquery: Computes AVG(e.score) for the outer course (WHERE e.course_id = c.course_id).
 * - Uncorrelated Subquery: Computes overall AVG(score) across entire ENROLLMENTS table.
 * - Filter: Correlated course average > Overall average.
 */
SELECT c.course_id, c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);


/* 
 * Task D3:
 * Requirement: Find the employee(s) with the highest salary in their own department, 
 *              using a correlated subquery (i.e., the employee's salary equals the max 
 *              salary among employees in the same department).
 * Logic:
 * - Table: EMPLOYEES e
 * - Correlated Subquery: SELECT MAX(sub.salary) FROM employees sub WHERE sub.department = e.department.
 * - Filter: e.salary = Correlated department maximum salary.
 */
SELECT 
    e.employee_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.department,
    e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(sub.salary)
    FROM employees sub
    WHERE sub.department = e.department
);


/* 
 * Task D4:
 * Requirement: Using IN with a subquery, list the names of courses that have never had 
 *              a single enrollment.
 * Logic:
 * - Table: COURSES
 * - Subquery: Retrieves distinct course_ids that exist in ENROLLMENTS.
 * - Filter: WHERE course_id NOT IN (...) identifies un-enrolled courses.
 * - Null-Safety: WHERE course_id IS NOT NULL ensures correct three-valued logic behavior.
 */
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id
    FROM enrollments
    WHERE course_id IS NOT NULL
);


-- =========================================================================================
-- SECTION E: Data Definition & Manipulation
-- =========================================================================================

/* 
 * Task E1:
 * Requirement: Add a new column advisor_id NUMBER to the STUDENTS table, referencing 
 *              employees(employee_id). Write the ALTER TABLE statement.
 * Logic:
 * - Target Table: STUDENTS
 * - Action: ADD column advisor_id of type NUMBER with FOREIGN KEY constraint referencing EMPLOYEES(employee_id).
 */
ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);


/* 
 * Task E2:
 * Requirement: Write an UPDATE statement that raises the salary of every employee in the 
 *              "Engineering" department by 5%.
 * Logic:
 * - Target Table: EMPLOYEES
 * - Operation: Multiply current salary by 1.05 (representing a 5% increase).
 * - Filter: WHERE department = 'Engineering'.
 */
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


/* 
 * Task E3:
 * Requirement: Write a DELETE statement that removes all enrollments with status = 'Active' 
 *              and a grade of 'C' and a score below 73. Before writing the DELETE, write the 
 *              equivalent SELECT you used to confirm which rows would be affected.
 * Logic:
 * - Step 1: Verification SELECT query to inspect candidate rows for deletion.
 * - Step 2: DELETE statement applying identical WHERE criteria.
 */

-- Verification query (inspect rows before deletion):
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Delete statement:
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* 
 * Task E4:
 * Requirement: Create a view called honor_roll that shows the full name, GPA, and enrollment 
 *              date of every student with a GPA of 3.7 or above, ordered by GPA descending. 
 *              Then write the single SELECT * FROM honor_roll query that would be used to check it.
 * Logic:
 * - Step 1: CREATE OR REPLACE VIEW honor_roll filtering GPA >= 3.7 and ordering by GPA DESC.
 * - Step 2: Verification query SELECT * FROM honor_roll.
 */

-- Create view statement:
CREATE OR REPLACE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Verification query:
SELECT * FROM honor_roll;


-- =========================================================================================
-- SECTION F: Bonus (Analytic Functions)
-- =========================================================================================

/* 
 * Task F1:
 * Requirement: Using a window function (RANK() or DENSE_RANK()), rank students by GPA within 
 *              their own enrollment cohort (group by enrollment_date, treating each distinct 
 *              date as a cohort). Show student name, enrollment date, GPA, and rank.
 * Logic:
 * - Table: STUDENTS
 * - Window Function: DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC).
 * - Partitioning: PARTITION BY enrollment_date segments students into date cohorts.
 * - Ordering: ORDER BY gpa DESC ranks students within each partition from highest to lowest.
 * - Outer Sort: ORDER BY enrollment_date, cohort_gpa_rank for clean cohort display.
 */
SELECT 
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (
        PARTITION BY enrollment_date 
        ORDER BY gpa DESC
    ) AS cohort_gpa_rank
FROM students
ORDER BY enrollment_date, cohort_gpa_rank;
