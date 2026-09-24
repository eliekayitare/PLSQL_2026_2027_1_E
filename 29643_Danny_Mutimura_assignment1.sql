--Section A: Filtering, Sorting, and Expressions 

A1. --Outputs the first name, last name, email, and GPA of students with a GPA of 3.5 or higher, sorted highest to lowest
SELECT first_name, last_name, email, gpa FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;
A2.--Outputs the course name, course code, and instructor for 4-credit Computer Science courses.
 SELECT course_name, course_code, instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;
A3.--Outputs each student's full name, GPA, and an academic standing status ('Honors', 'Good', or 'Probation') sorted by GPA descending.
 SELECT first_name || ' ' || last_name AS student_name, gpa, CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 THEN 'Good' ELSE 'Probation' END AS standing FROM students ORDER BY gpa DESC;
A4.--Outputs the full name and enrollment date for students enrolled on or after January 1, 2024 with a @email.com address, sorted chronologically.
 SELECT first_name || ' ' || last_name AS student_name, enrollment_date FROM students WHERE email LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date ASC;


--Section B: Aggregation and Grouping

B1.--Outputs each department along with its average employee salary rounded to two decimal places, sorted from highest to lowest.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary FROM employees GROUP BY department ORDER BY avg_salary DESC;
B2.--Outputs all courses and their total enrollment counts (including zero-enrollment courses), ordered by most to least enrolled.
SELECT c.course_name, COUNT(e.course_id) AS total_enrolled FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name ORDER BY total_enrolled DESC;
B3.--Outputs only courses with more than 5 enrollments alongside their total enrolled student counts, ordered from highest to lowest.
SELECT c.course_name, COUNT(e.course_id) AS total_enrolled FROM courses c JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name HAVING COUNT(e.course_id) > 5 ORDER BY total_enrolled DESC;
B4.--Outputs students' full names alongside their overall average exam score (rounded to 1 decimal place), ordered from highest score to lowest.
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS avg_score FROM students s JOIN enrollments e ON s.student_id = e.student_id WHERE e.score IS NOT NULL GROUP BY s.student_id, s.first_name, s.last_name ORDER BY avg_score DESC;
B5.--Outputs the single highest, lowest, and overall average GPA across all students in the database. 
SELECT  MAX(gpa) AS highest_gpa,  MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa FROM students;

--Section C: Joins 

C1.--Outputs a combined list showing each student's full name, course name, and letter grade for all existing enrollments.
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade FROM enrollments e JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;
C2.--Outputs every course along with its offering department's budget (including courses linked to departments without budget data).
SELECT  c.course_name, c.department, d.budget FROM courses c LEFT JOIN departments d  ON c.department = d.department_name;
C3.--Outputs all employees alongside their manager's full name, displaying 'No Manager' for top-level staff.
SELECT  e.first_name || ' ' || e.last_name AS employee_name, CASE  WHEN m.employee_id IS NULL THEN 'No Manager' ELSE m.first_name || ' ' || m.last_name  END AS manager_name FROM employees e LEFT JOIN employees m  ON e.manager_id = m.employee_id;
C4.--Outputs the ID, full name, and email of students who are currently not enrolled in any courses.
SELECT  s.student_id, s.first_name || ' ' || s.last_name AS student_name, s.email FROM students s LEFT JOIN enrollments e  ON s.student_id = e.student_id WHERE e.student_id IS NULL;
C5.--Outputs all departments, their manager's full name (or 'No Manager'), and the total number of assigned employees per department.
SELECT  d.department_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name, COUNT(e.employee_id) AS total_employees FROM departments d LEFT JOIN employees m  ON d.manager_id = m.employee_id LEFT JOIN employees e  ON d.department_name = e.department GROUP BY d.department_id,  d.department_name, m.first_name, m.last_name;

--Section D: Subqueries 

D1.--Outputs the full names of all students who are enrolled in the course with code 'CS202'.
SELECT  first_name || ' ' || last_name AS student_name FROM students WHERE student_id IN ( SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202')); 
D2.--Outputs courses whose average student exam score is strictly higher than the overall average score across all courses.
SELECT  c.course_id, c.course_name, c.course_code FROM courses c WHERE ( SELECT AVG(e_inner.score) FROM enrollments e_inner WHERE e_inner.course_id = c.course_id) > ( SELECT AVG(e_all.score) FROM enrollments e_all);
D3.--Outputs the highest-earning employee(s) within each department alongside their salary, ordered alphabetically by department.
SELECT  e.employee_id, e.first_name || ' ' || e.last_name AS employee_name, e.department, e.salary FROM employees e WHERE e.salary = ( SELECT MAX(sub.salary) FROM employees sub WHERE sub.department = e.department) ORDER BY e.department ASC;
D4.--Outputs the course name and code for courses that currently have zero student enrollments.
SELECT  course_name, course_code FROM courses WHERE course_id NOT IN ( SELECT DISTINCT course_id FROM enrollments WHERE course_id IS NOT NULL);

--Section E: Data Definition & Manipulation 

E1.--Adds an advisor_id column to the students table linking to the employees table as a foreign key constraint.
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);
E2.--Increases the salary of all employees working in the 'Engineering' department by 5%.
UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';
E3.--Displays all active enrollment records where the student earned a grade of 'C' with a score below 73 before deletion.
SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;
-- removes all active enrollment records where the grade is 'C' and the score is below 73.
 DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;
E4.--Creates a virtual view named honor_roll listing high-performing students (GPA $\ge$ 3.7) ordered from highest to lowest GPA.
CREATE OR REPLACE VIEW honor_roll AS SELECT  first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
--outputs all student records stored inside the honor_roll view.
    SELECT * FROM honor_roll;

-- Section F: Bonus

--Ranks students by GPA within each distinct enrollment date group while keeping students ordered chronologically and by rank.
 SELECT  first_name || ' ' || last_name AS student_name, enrollment_date, gpa, DENSE_RANK() OVER ( PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank FROM students ORDER BY enrollment_date ASC, gpa_rank ASC;