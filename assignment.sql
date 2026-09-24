SELECT first_name,last_name,email FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;

SELECT course_name,course_code,instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;

SELECT first_name || ' ' || last_name AS student_name,gpa,CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good' ELSE 'Probation' END AS standing FROM students ORDER BY gpa DESC;

SELECT first_name || ' ' || last_name AS student_name,email,enrollment_date FROM students WHERE LOWER(email) LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date ASC;

SELECT d.department_name,ROUND(AVG(e.salary), 2) AS avg_salary FROM departments d LEFT JOIN employees e ON d.department_name = e.department GROUP BY d.department_name ORDER BY avg_salary DESC NULLS LAST;

SELECT c.course_name, COUNT(e.enrollment_id) AS total_enrolled FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name ORDER BY total_enrolled DESC, c.course_name ASC;

SELECT c.course_name, COUNT(e.enrollment_id) AS total_enrolled FROM courses c JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name HAVING COUNT(e.enrollment_id) > 5 ORDER BY total_enrolled DESC;

SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS average_score FROM students s JOIN enrollments e ON s.student_id = e.student_id GROUP BY s.student_id, s.first_name, s.last_name HAVING COUNT(e.score) >= 1 ORDER BY average_score DESC;

SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa FROM students;

SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade FROM enrollments e JOIN students s ON e.student_id = s.student_id JOIN courses c ON e.course_id = c.course_id;

SELECT c.course_name, c.department, d.budget AS department_budget FROM courses c LEFT JOIN departments d ON c.department = d.department_name;

SELECT emp.first_name || ' ' || emp.last_name AS employee_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name FROM employees emp LEFT JOIN employees mgr ON emp.manager_id = mgr.employee_id;

SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id WHERE e.student_id IS NULL;

SELECT d.department_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS department_manager, COUNT(emp.employee_id) AS total_employees FROM departments d LEFT JOIN employees mgr ON d.manager_id = mgr.employee_id LEFT JOIN employees emp ON d.department_name = emp.department GROUP BY d.department_id, d.department_name, mgr.first_name, mgr.last_name;

SELECT first_name || ' ' || last_name AS student_name FROM students WHERE student_id IN ( SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202'));

SELECT c.course_id, c.course_name FROM courses c WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id) > (SELECT AVG(score)FROM enrollments);

SELECT e_outer.employee_id, e_outer.first_name || ' ' || e_outer.last_name AS employee_name, e_outer.department, e_outer.salary FROM employees e_outer WHERE e_outer.salary = ( SELECT MAX(e_inner.salary) FROM employees e_inner WHERE e_inner.department = e_outer.department ) ORDER BY e_outer.salary DESC;

SELECT course_id, course_code, course_name FROM courses WHERE course_id NOT IN (SELECT DISTINCT course_id FROM enrollments);

ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);

UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';

COMMIT;

SELECT enrollment_id,student_id,course_id,grade,score,status FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

COMMIT;

SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;

SELECT * FROM honor_roll;

SELECT first_name || ' ' || last_name AS student_name, enrollment_date, gpa, DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank_in_cohort FROM students ORDER BY enrollment_date ASC, gpa_rank_in_cohort ASC;


CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name,gpa, enrollment_date FROM students WHERE  gpa >= 3.7 ORDER BY  gpa DESC;

SELECT * FROM honor_roll;



