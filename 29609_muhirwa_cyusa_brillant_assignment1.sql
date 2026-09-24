SECTION A
--A1 THIS IS the first name, last name, and email of all students with a GPA of 3.5 or higher, ordered from highest to lowest GPA. 
select first_name,last_name,email from students where  gpa>=3.5 order by gpa DESC;
--A2  all courses in the "Computer Science" department that carry 4 credits, showing course name, course code, and instructor. 
select course_name,course_code,instructor from courses where department= 'Computer Science' and credits='4';
--A3  a report of every student's name and a new column standing that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0.
SELECT first_name, last_name, CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good' ELSE 'Probation' END AS standing FROM students;
--A4  all students whose email domain is email.com and who enrolled on or after 1JAN-2024, showing name and enrollment date, sorted by enrollment date. 
SELECT first_name, last_name, enrollment_date FROM students WHERE email LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date;

SECTION B
--B1  the department name and the average salary of its employees, rounded to 2 decimal places. Order by average salary descending.
SELECT department,  ROUND(AVG(salary), 2) AS salary FROM employees GROUP BY department ORDER BY salary DESC;
--B2 each course's course name and how many students are enrolled in it 
SELECT c.course_name, COUNT(e.course_id) AS enrollment_count FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_name ORDER BY enrollment_count DESC;
--B3  only the courses that have more than 5 enrollments.
SELECT c.course_name, COUNT(e.course_id) AS enrollment_count FROM courses c JOIN enrollments e   ON c.course_id = e.course_id GROUP BY c.course_name HAVING COUNT(e.course_id) > 5;
--B4 full name and their average score across all their enrollments, but only include students who have at least one enrollment with a non-NULL score. Round the average to 1 decimal place. 
SELECT s.first_name || ' ' || s.last_name AS full_name,   ROUND(AVG(e.score), 1) AS average_score FROM students s JOIN enrollments e ON s.student_id = e.student_id GROUP BY s.first_name, s.last_name HAVING COUNT(e.score) > 0;
--B5  the highest, lowest, and average GPA across all students in a single query, each in its own labeled column. 
select max(gpa) as highest_gpa,min(gpa) as lowest_gpa, avg(gpa) as average_gpa from students;

SECTION C
--C1 student full name, course name, and grade. , using an inner join across the three relevant tables.
SELECT s.first_name || ' ' || s.last_name AS full_name,   c.course_name,  e.grade FROM students s INNER JOIN enrollments e ON s.student_id = e.student_id INNER JOIN courses c ON e.course_id = c.course_id;
--C2 course together with the department's budget for the department that offers it .
SELECT c.course_name, d.budget FROM courses c LEFT JOIN departments d ON c.department = d.department_name;
--C3  list OF every employee's name next to their manager's name
SELECT e.first_name || ' ' || e.last_name AS employee_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name FROM employees e LEFT JOIN employees m ON e.manager_id = m.employee_id;
--C4  students who have no enrollments at all USING JOIN
SELECT s.student_id, s.first_name, s.last_name FROM students s LEFT JOIN enrollments e   ON s.student_id = e.student_id WHERE e.student_id IS NULL;
--C5 List every department along with the name of its manager and the number of employees in department
SELECT d.department_name,e.first_name || ' ' || e.last_name AS manager_name, COUNT(emp.employee_id) AS employee_count FROM departments d LEFT JOIN employees e ON d.manager_id = e.employee_id LEFT JOIN employees emp ON d.department_name = emp.department GROUP BY d.department_name, e.first_name, e.last_name;

SECTION D
--D1  the names of students who are enrolled in "PL/SQL Programming" (course code CS202).
SELECT first_name, last_name FROM students WHERE student_id IN ( SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202'));
--D2  every course whose average enrollment score is above the overall average score across all enrollments. 
SELECT c.course_name FROM courses c WHERE (    SELECT AVG(e.score)    FROM enrollments e    WHERE e.course_id = c.course_i) > (    SELECT AVG(score)    FROM enrollments);
--D3  the employee(s) with the highest salary in their own department, using a correlated subquery
SELECT first_name,       last_name,       salary,       departmentFROM employees eWHERE salary = (    SELECT MAX(salary)    FROM employees    WHERE department = e.department);
--D4  the names of courses that have never had a single enrollment.
SELECT course_name FROM coursesWHERE course_id NOT IN (    SELECT course_id    FROM enrollments);

SECTION E
--E1  a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id)
--this is arleady created
--E2 UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%
SELECT employee_id, first_name, last_name, department, salary FROM employees WHERE department = 'Engineering';
--THIS WAS ALREADY CREATED I'M SHOWING YOU HOW I DID IT
--E3  DELETE statement that removes all enrollments with status = 'Active' and a grade of 'C' and a score below 73
SELECT * FROM enrollments WHERE status = 'Active'  AND grade = 'C'  AND score < 73; DELETE FROM enrollments WHERE status = 'Active'  AND grade = 'C'  AND score < 73;
--E4 a view called honor_roll that shows the full name, GPA, and enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending
create view CREATE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name,       gpa,       enrollment_dateFROM studentsWHERE gpa >= 3.7ORDER BY gpa DESC;Check viewSELECT *FROM honor_roll;

SECTION F
--F rank students by GPA within their own enrollment cohort (group by enrollment_date, treating each distinct date as a cohort). Show student name, enrollment date, GPA, and rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students;
