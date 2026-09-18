SECTION A: FILTERING, SORTING, AND EXPRESSIONS


A1: List the first name, last name, and email of all students 
with a GPA of 3.5 or higher, ordered from highest to lowest GPA. 

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


A2: List all courses in the "Computer Science" department that carry 4 credits, 
showing course name, course code, and instructor. 

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


A3: Using CASE, produce a report of every student's name and a new column standing 
that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 3.0 and 3.69, 
and 'Probation' for anything below 3.0. 

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


A4: List all students whose email domain is email.com and who enrolled on or after 1JAN-2024, 
showing name and enrollment date, sorted by enrollment date. 
(Use enrollment_date from STUDENTS, not ENROLLMENTS.) 

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;




SECTION B: AGGREGATION AND GROUPING


B1: For each department, 
show the department name and the average salary of its employees, 
rounded to 2 decimal places. Order by average salary descending. 

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


B2: Show each course's course name and how many students are enrolled in it (count of rows in ENROLLMENTS per course_id), 
including courses with zero enrollments. Order by enrollment count descending.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrolled_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrolled_count DESC;


B3: Using HAVING, list only the courses that have more than 5 enrollments. 

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrolled_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrolled_count DESC;