SECTION A: FILTERING, SORTING, AND EXPRESSIONS


A1: List students with a GPA of 3.5 or higher.
The WHERE clause filters students whose GPA is at least 3.5.
The ORDER BY clause sorts the students from the highest GPA
to the lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


A2: List Computer Science courses that carry 4 credits.
The WHERE clause filters courses belonging to the Computer Science
department and having exactly 4 credits.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


A3: Report every student's name and academic standing.
The CASE expression assigns a standing based on each student's GPA.
Honors is for GPA 3.7 or higher, Good is for GPA from 3.0 to 3.69,
and Probation is for GPA below 3.0.

SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


A4: List students whose email domain is email.com
and whose enrollment date is on or after January 1, 2024.
The LIKE condition checks the email domain.
The date condition filters students enrolled from January 1, 2024 onward.
The ORDER BY clause sorts the results by enrollment date.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;




SECTION B: AGGREGATION AND GROUPING


B1: Calculate the average salary for each department.
The AVG function calculates the average salary per department.
ROUND rounds the average salary to two decimal places.
GROUP BY creates one result for each department.
ORDER BY sorts departments from the highest average salary
to the lowest average salary.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;