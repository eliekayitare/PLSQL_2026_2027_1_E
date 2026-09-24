/* =========================================================
   INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
   ASSIGNMENT 1 - SQL MASTERY
   ========================================================= */


/* =========================================================
   SECTION A: FILTERING, SORTING AND EXPRESSIONS
   ========================================================= */


/* A1: Display students with GPA of 3.5 or higher,
   showing their first name, last name and email,
   sorted from highest GPA to lowest GPA. */
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


/* A2: Display Computer Science courses that have 4 credits,
   including the course name, course code and instructor. */
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


/* A3: Classify students according to their GPA.
   GPA 3.7 or higher = Honors,
   GPA 3.0 to 3.69 = Good,
   GPA below 3.0 = Probation. */
SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


/* A4: Display students whose email ends with email.com
   and whose enrollment date is on or after January 1, 2024.
   Sort by enrollment date. */
SELECT first_name,
       last_name,
       email,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


/* =========================================================
   SECTION B: AGGREGATION
   ========================================================= */


/* B1: Calculate the average salary for each department
   and sort departments from highest to lowest average salary. */
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


/* B2: Display every course and the number of students enrolled.
   Include courses with zero enrollments. */
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


/* B3: Display courses that have more than 5 enrollments. */
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
INNER JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;


/* B4: Display each student's full name and their average score
   across enrollments. Only students with at least one
   non-null score are included. */
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name;


/* B5: Find the highest, lowest and average GPA
   across all students. */
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


/* =========================================================
   SECTION C: JOINS
   ========================================================= */


/* C1: Display every enrollment with the student's full name,
   course name and grade using inner joins. */
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;


/* C2: Display every course together with the budget
   of its corresponding department. */
SELECT c.course_name,
       c.course_code,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


/* C3: Display each employee and their manager.
   Show "No Manager" when the employee has no manager. */
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


/* C4: Display students who have not enrolled in any course.
   This uses a LEFT JOIN and a missing-side filter. */
SELECT s.first_name || ' ' || s.last_name AS student_name,
       s.student_id
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


/* C5: Display each department, its manager and the number
   of employees working in that department. */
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


/* =========================================================
   SECTION D: SUBQUERIES
   ========================================================= */


/* D1: Display students enrolled in PL/SQL Programming
   using subqueries instead of joins. */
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


/* D2: Display courses whose average enrollment score
   is higher than the overall average enrollment score.
   This uses a correlated subquery. */
SELECT c.course_name,
       c.course_code
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);


/* D3: Display employees who have the highest salary
   within their own department.
   This uses a correlated subquery. */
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


/* D4: Display courses that have never been enrolled in
   using NOT IN with a subquery. */
SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


/* =========================================================
   SECTION E: DDL AND DML
   ========================================================= */


/* E1: Add an advisor_id column to the STUDENTS table. */
ALTER TABLE students
ADD advisor_id NUMBER;


/* E1: Create a foreign key from STUDENTS.advisor_id
   to EMPLOYEES.employee_id. */
ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


/* E2: Preview employees in the Engineering department
   before increasing their salaries. */
SELECT employee_id,
       first_name,
       last_name,
       salary
FROM employees
WHERE department = 'Engineering';


/* E2: Increase the salary of all Engineering employees by 5%. */
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


/* E2: Verify the updated Engineering employee salaries. */
SELECT employee_id,
       first_name,
       last_name,
       salary
FROM employees
WHERE department = 'Engineering';


/* E2: Save the salary changes. */
COMMIT;


/* E3: Preview enrollments that are Active,
   have grade C, and have a score below 73. */
SELECT enrollment_id,
       student_id,
       course_id,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* E3: Delete Active enrollments with grade C
   and score below 73. */
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* E3: Verify that no matching enrollments remain. */
SELECT enrollment_id,
       student_id,
       course_id,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


/* E3: Save the deletion. */
COMMIT;


/* E4: Create the honor_roll view for students
   with GPA of 3.7 or higher. */
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS student_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;


/* E4: Display the honor roll with the highest GPA first. */
SELECT *
FROM honor_roll
ORDER BY gpa DESC;


/* =========================================================
   SECTION F: BONUS - WINDOW FUNCTION
   ========================================================= */


/* F: Rank students by GPA within each enrollment-date cohort.
   Students with the same GPA receive the same rank. */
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