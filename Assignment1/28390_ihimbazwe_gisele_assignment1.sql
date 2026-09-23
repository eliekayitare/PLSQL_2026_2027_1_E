/*

INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
ASSIGNMENT 1 - SQL MASTERY
Student ID: 28390
Name: Ihimbazwe Gisele


*/

SECTION A 

/* A1. Students with GPA 3.5 or higher,
   ordered from highest GPA to lowest. */

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


/* A2. Computer Science courses with exactly 4 credits.
   Display course name, code and instructor. */

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


/* A3. Display each student's academic standing using CASE.
   Honors = GPA 3.7 or higher
   Good = GPA from 3.0 to 3.69
   Probation = GPA below 3.0 */

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


/* A4. Students whose email ends with email.com
   and whose enrollment date is on or after January 1, 2024.
   Use STUDENTS.enrollment_date. */

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


/* 
   SECTION B - AGGREGATION AND GROUPING
   */


/* B1. Calculate the average salary for each department,
   rounded to two decimal places, highest average first. */

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


/* B2. List every course and its enrollment count,
   including courses with zero enrollments. */

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


/* B3. List courses that have more than 5 enrollments.
   Use HAVING to filter grouped results. */

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;


/* B4. Display every student with their average score
   across enrollments.
   Only students with at least one non-NULL score are included.
   Average is displayed to one decimal place. */

SELECT s.first_name,
       s.last_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


/* B5. Find the highest, lowest and average GPA
   in one query. */

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


/* 
   SECTION C - JOINS
    */


/* C1. List each enrollment with the student's full name,
   course name and grade using an inner join across
   students, enrollments and courses. */

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;


/* C2. List every course with its department budget.
   Match courses.department with departments.department_name.
   Keep courses even when no department match exists. */

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


/* C3. Self-join EMPLOYEES to display each employee
   and their manager.
   Employees without managers display 'No Manager'. */

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


/* C4. List students who have no enrollments.
   Use a JOIN and filter for the missing side.
   Do not use a subquery. */

SELECT s.first_name,
       s.last_name,
       s.email
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


/* C5. Display every department, its manager's name,
   and the number of employees in that department.
   Include departments with zero employees. */

SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY d.department_id,
         d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;


/* 
   SECTION D - SUBQUERIES
   */


/* D1. Using a subquery, find students enrolled
   in PL/SQL Programming (CS202).
   Do not use a join. */

SELECT first_name,
       last_name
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


/* D2. Using a correlated subquery, find courses whose
   average enrollment score is greater than the overall
   average score across all enrollments. */

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);


/* D3. Using a correlated subquery, find employees whose
   salary is the highest within their own department. */

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


/* D4. Using IN with a subquery, find courses that have
   never had an enrollment. */

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


/* 
   SECTION E - DATA DEFINITION AND MANIPULATION
   */


/* E1. Add advisor_id to STUDENTS and make it a foreign key
   referencing EMPLOYEES(employee_id). */

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


/* E2. Increase the salary of every Engineering employee
   by 5 percent. */

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


/* E3. First preview the enrollments that will be deleted.
   Conditions:
   - status is Active
   - grade is C
   - score is below 73 */

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* E3. Delete the rows confirmed by the SELECT above. */

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* E4. Create the honor_roll view containing students
   with GPA 3.7 or above. */

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;


/* E4. Display the honor roll ordered by GPA descending. */

SELECT *
FROM honor_roll
ORDER BY gpa DESC;


/* 
   SECTION F - BONUS
    */


/* F1. Rank students by GPA within their own
   enrollment-date cohort using RANK(). */

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;