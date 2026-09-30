A1
--students with GPA>=3.5,higest to lowest
--filters on GPA, order descending
select first_name,last_name,email 
from students
where GPA>=3.5 
ORDER BY GPA desc;


A2
--4 credits computer science courses
--filters directly on the department in courses
select course_name,course_code,instructor
from courses
where department='computer science'
and credits =4;


A3
--CASE
--GPA into honors, good and probation
select first_name,last_name,GPA,
CASE
when GPA >=3.7 then'Honors'
when GPA between 3.0 and 3.69 then'Good'
when GPA >0 and GPA <3.0 then'Probation'
else'invalid'
end as standing
from students;


A4
--students withemail.com
--filter by enrollment date
select first_name,last_name,enrollment_date
from students
where email like'%@email.com'
and enrollment_date>=DATE'2024-01-01'
order by enrollment_date;


B1
--Average salary per department, rounded to 2 decimals, highest first
-- GROUP BY department, ROUND() applied to AVG()
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS avg_salary
FROM EMPLOYEES e
JOIN DEPARTMENTS d ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


B2
--Enrollment count per course, including courses with zero enrollments
-- LEFT JOIN keeps unmatched courses, COUNT counts only non-null enrollment rows
SELECT c.course_name, COUNT(en.enrollment_id) AS enrollment_count
FROM COURSES c
LEFT JOIN ENROLLMENTS en ON c.course_id = en.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;
 

 B3
-- Courses with more than 5 enrollments, using HAVING
-- HAVING filters on the aggregated count after grouping
SELECT c.course_name, COUNT(en.enrollment_id) AS enrollment_count
FROM COURSES c
JOIN ENROLLMENTS en ON c.course_id = en.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5
ORDER BY enrollment_count DESC;
 
 
 B4
-- Average score per student, only students with at least one scored enrollment
-- AVG() ignores NULLs automatically; HAVING ensures at least one non-null score exists
SELECT s.first_name || ' ' || s.last_name AS full_name,
ROUND(AVG(en.score), 1) AS avg_score
FROM STUDENTS s
JOIN ENROLLMENTS en ON s.student_id = en.student_id
WHERE en.score IS NOT NULL
GROUP BY s.first_name || ' ' || s.last_name
HAVING COUNT(en.score) >= 1;
 
 
 B5
-- Highest, lowest, and average GPA in one query
-- Three aggregate functions over the whole STUDENTS table, no GROUP BY needed
SELECT MAX(gpa) AS highest_gpa,
MIN(gpa) AS lowest_gpa,
ROUND(AVG(gpa), 2) AS average_gpa
FROM STUDENTS;
 

  C1
--Enrollment list with student name, course name, and grade (inner join x3)
-- INNER JOIN across STUDENTS, ENROLLMENTS, COURSES
SELECT s.first_name || ' ' || s.last_name AS student_name,
c.course_name,en.grade
FROM ENROLLMENTS en
JOIN STUDENTS s ON en.student_id = s.student_id
JOIN COURSES c ON en.course_id = c.course_id;
 
 
C2
--Every course with its department's budget, keeping unmatched courses
-- LEFT JOIN from COURSES so courses with no matching department still appear
SELECT c.course_name, d.budget
FROM COURSES c
LEFT JOIN DEPARTMENTS d ON c.department = d.department_name;
 
 
 C3
--Self-join on EMPLOYEES for employee/manager names
-- Second alias of EMPLOYEES represents the manager row; NVL substitutes 'No Manager'
SELECT e.first_name || ' ' || e.last_name AS employee_name,
NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM EMPLOYEES e
LEFT JOIN EMPLOYEES m ON e.manager_id = m.employee_id;
 
 
C4
--Students with no enrollments at all (JOIN + filter on missing side, no subquery)
-- LEFT JOIN then WHERE enrollment side IS NULL finds the unmatched students
SELECT s.first_name, s.last_name
FROM STUDENTS s
LEFT JOIN ENROLLMENTS en ON s.student_id = en.student_id
WHERE en.student_id IS NULL;
 
 
C5 
--Each department with its manager's name and employee count
-- Two joins: DEPARTMENTS to EMPLOYEES (manager) and DEPARTMENTS to EMPLOYEES (headcount)
SELECT d.department_name,
NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
COUNT(e.employee_id) AS employee_count
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES m ON d.manager_id = m.employee_id
LEFT JOIN EMPLOYEES e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;
 
 
 D1
--Students enrolled in "PL/SQL Programming" (CS202), via subquery
-- Inner subquery finds the course_id, outer query finds enrolled students by that id
SELECT first_name, last_name
FROM STUDENTS
WHERE student_id IN (
SELECT student_id FROM ENROLLMENTS
WHERE course_id = (SELECT course_id FROM COURSES WHERE course_code = 'CS202')
);
 
 
D2
--Courses whose average score is above the overall average score (correlated subquery)
-- The inner AVG(score) is correlated to each course via course_id; outer AVG is the overall benchmark
SELECT c.course_name
FROM COURSES c
WHERE (SELECT AVG(en.score) FROM ENROLLMENTS en WHERE en.course_id = c.course_id)
    > (SELECT AVG(score) FROM ENROLLMENTS);
 
 
D3 
--Employee(s) earning the max salary within their own department (correlated subquery)
-- Inner query recomputes the department max salary for each outer row's department
SELECT e.first_name, e.last_name, e.department, e.salary
FROM EMPLOYEES e
WHERE e.salary = (
    SELECT MAX(e2.salary) FROM EMPLOYEES e2 WHERE e2.department = e.department
);

 
D4
--Courses that have never had an enrollment, using IN with a subquery
-- NOT IN excludes any course_id that appears in ENROLLMENTS
SELECT course_name
FROM COURSES
WHERE course_id NOT IN (
    SELECT course_id FROM ENROLLMENTS WHERE course_id IS NOT NULL
);
 

E1 
--Add advisor_id column to STUDENTS, referencing EMPLOYEES
ALTER TABLE STUDENTS
ADD advisor_id NUMBER
CONSTRAINT fk_students_advisor REFERENCES EMPLOYEES(employee_id);
 
 
E2
--Raise Engineering department salaries by 5%
UPDATE EMPLOYEES
SET salary = salary * 1.05
WHERE department = 'Engineering';
 
 
E3a:
--SELECT to confirm which rows the DELETE below will affect
SELECT * FROM ENROLLMENTS
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
 
 
E3b: 
--DELETE the confirmed rows
DELETE FROM ENROLLMENTS
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
 
 
E4a: 
--Create honor_roll view (GPA >= 3.7, ordered by GPA descending)
--CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,gpa,enrollment_date
FROM STUDENTS
WHERE gpa >= 3.7
ORDER BY gpa DESC;
 
 
E4b:
--SELECT USER FROM DUAL;
--SELECT view_name FROM user_views WHERE view_name = 'HONOR_ROLL';
DESC students;
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,gpa,enrollment_date
FROM STUDENTS
WHERE gpa >= 3.7
ORDER BY gpa DESC;
SELECT * FROM honor_roll ORDER BY gpa DESC;
 

F1
--Rank students by GPA within their enrollment-date cohort
-- PARTITION BY groups rows into cohorts by enrollment_date; RANK() orders within each cohort
SELECT first_name || ' ' || last_name AS full_name, enrollment_date, gpa,
RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM STUDENTS
ORDER BY enrollment_date, cohort_rank;

commit;