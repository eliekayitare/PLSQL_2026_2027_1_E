=====ASSIGNMENT 1=====
NAMES:HIRWA JOSHUA
STUDENT ID: 28324
-- ============================================
--SECTION A:FILTERING,SORTING AND EXPRESSIONS 
--=============================================  

-- A1:STUDENTS WITH GPA >= 3.5,showing first_name,Last_name,Email ordered from highest to lowest GPA.
select first_name,last_name,email,gpa from students where gpa >= 3.5 order by gpa desc;

-- A2: Courses in the "Computer Science" department with 4 credits,
-- showing course name, course code, and instructor.
select course_name,course_code,instructor from courses where department = 'Computer Science' and credits = 4;

-- A3: Using CASE to classify each student's standing based on GPA:
-- 'Honors' for GPA >= 3.7, 'Good' for 3.0-3.69, 'Probation' below 3.0.
select first_name,last_name,gpa,
case 
    when gpa >= 3.7 then 'Honors'
    when gpa >= 3.0 then 'Good'
    else 'Probation'
end as standing
FROM students;

-- A4: Students whose email domain is email.com and who enrolled on or
-- after 1-JAN-2024, using enrollment_date from STUDENTS (not ENROLLMENTS),
-- showing name and enrollment date, sorted by enrollment date.
select first_name,last_name,enrollment_date from students where email like '%@email.com' and enrollment_date >= '2024-01-01' 
order by enrollment_date;
  ||=======================================||
  == SECTION B: AGGREGATION AND GROUPING ==
  ||=======================================||


 --/ B1.Average salary per department, rounded to 2 decimals, ordered from highest to lowest average salary.
 SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Each course's name and how many students are enrolled, including courses with zero enrollments (LEFT JOIN), sorted by
-- enrollment count descending.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;
-- B3: Using HAVING, only show courses with more than 5 enrollments.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Each student's full name and their average score across
-- enrollments, only for students with at least one non-NULL score,
-- rounded to 1 decimal place.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name
ORDER BY avg_score DESC;

--B5Highest, lowest, and average GPA across all students,each in its own labeled column.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


||==============================================================================================
=============SECTION C: JOINS==================================================================
==============================================================================================||

-- C1: List each enrollment as: student full name, course name, and grade. For all enrollments, using an inner join across the three relevant tables.


SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

--C2: List every course together with the department's budget for the department that offers it (match on courses.department to departments.department_name). Include courses even if no matching department budget is found.
SELECT c.course_name, 
       c.department, 
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

--C3: Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. For employees with no manager, show 'No Manager' instead of NULL.
SELECT e.first_name || ' ' || e.last_name AS employee_name, 
    CASE 
        WHEN e.manager_id IS NULL THEN 'No Manager'
        ELSE m.first_name || ' ' || m.last_name
    END AS manager_name 
FROM employees e 
LEFT JOIN employees m ON e.manager_id = m.employee_id;

--C4: List all students who have no enrollments at all (use a JOIN and filter for the missing side; do not use a subquery here).

SELECT s.FIRST_NAME || ' ' || s.LAST_NAME as STUDENT_NAME 
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e ON s.STUDENT_ID= e.STUDENT_ID
WHERE e.STUDENT_ID IS NULL;

-- C5 List every Department along with the name of its manager(joinDepartments.manager_id to employees.employee_id).and the number of employees in that department(from EMPLOYEES.department matching by name).One row per department.

SELECT d.department_name,m.first_name || ' ' || m.last_name AS manager_name,COUNT(e.employee_id) AS Total_Employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;



||==============================================================================================
=============SECTION D: SUBQUERIES==================================================================
==============================================================================================||

--D1: Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202).


SELECT FIRST_NAME ||' ' || LAST_NAME AS Full_name from STUDENTS
WHERE STUDENT_ID IN(
SELECT STUDENT_ID FROM ENROLLMENTS 
WHERE COURSE_ID IN(
SELECT COURSE_ID FROM COURSES 
WHERE COURSE_CODE = 'CS202'));

-- D2: Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments.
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

-- D3: Find the employee(s) with the highest salary in their own department, using a correlated subquery (i.e., the employee's salary equals the max salary among employees in the same department).

SELECT e1.first_name || ' ' || e1.last_name AS employee_name, 
       e1.department, 
       e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e1.department
);

-- D4: Using IN with a subquery, list the names of courses that have never had a single enrollment.
SELECT COURSE_NAME FROM COURSES
WHERE COURSE_ID NOT IN (
    SELECT COURSE_ID FROM ENROLLMENTS
);

--============================================================================================
-- SECTION E: DATA DEFINITION AND MANIPULATION
--============================================================================================

--E1: Add a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id). Write the ALTER TABLE statement (do not just describe it).

ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

--E2: Write an UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%.

UPDATE EMPLOYEES
SET SALARY = SALARY *1.05
WHERE DEPARTMENT= 'Engineering';
-- E3: First, SELECT to confirm which rows would be deleted.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: Create the honor_roll view.

CREATE VIEW honor_roll AS
SELECT s.first_name || ' ' || s.last_name AS full_name,
       s.gpa,
       s.enrollment_date
FROM students s
WHERE s.gpa >= 3.7
ORDER BY s.gpa DESC;


--||-=========== section f: BONUS=========-||
--||=======================================||
--F1: Rank Students by GPA within their enrollment cohort(grouped by enrollment_date,treating each distinct date as a cohort).

SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
       FROM students
       ORDER BY enrollment_date, gpa_rank;


       