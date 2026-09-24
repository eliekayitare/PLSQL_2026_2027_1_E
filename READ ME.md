SQL  Assignment:Query Logic and Explanations.

Section A: Filtering, Sorting, and Expressions


A1:Lecture firstly the query will Isolates students meeting an academic GPA threshold ($\ge 3.5$) and ranks top performers at the top.
SELECT first_name,last_name,email FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;

A2:Finds specific core curriculum courses that satisfy two mandatory criteria simultaneously.
SELECT course_name,course_code,instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;

A3:Categorizes students into academic standing tiers based on defined GPA ranges using conditional logic.
SELECT first_name || ' ' || last_name AS student_name,gpa,CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good' ELSE 'Probation' END AS standing FROM students ORDER BY gpa DESC;

A4:Lecturer this query will  Tracks recent student enrollments using specific domain addresses while ensuring case insensitivity.
SELECT first_name || ' ' || last_name AS student_name,email,enrollment_date FROM students WHERE LOWER(email) LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date ASC;


Section B: Aggregation and Grouping


B1:The according aggregation and grouping this query Calculates departmental salary averages without excluding departments currently without staff.
SELECT d.department_name,ROUND(AVG(e.salary), 2) AS avg_salary FROM departments d LEFT JOIN employees e ON d.department_name = e.department GROUP BY d.department_name ORDER BY avg_salary DESC NULLS LAST;

B2:Counts enrollment popularity across all courses, ensuring courses with zero enrollments display a count of 0.
SELECT c.course_name, COUNT(e.enrollment_id) AS total_enrolled FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name ORDER BY total_enrolled DESC, c.course_name ASC;

B3:Execution the query Mechanism: COUNT(e.enrollment_id) counts non-NULL matching IDs from the right table, correctly returning 0 for un-enrolled courses preserved by LEFT JOIN.
SELECT c.course_name, COUNT(e.enrollment_id) AS total_enrolled FROM courses c JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name HAVING COUNT(e.enrollment_id) > 5 ORDER BY total_enrolled DESC;

B4:The must Calculates student performance averages while ignoring missing or unscored entries.
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS average_score FROM students s JOIN enrollments e ON s.student_id = e.student_id GROUP BY s.student_id, s.first_name, s.last_name HAVING COUNT(e.score) >= 1 ORDER BY average_score DESC;

B5:Generates top-level summary metrics across the entire student population in a single row and also according to the last session the output.
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa FROM students;


Section C: Joins & Relational Mapping


C1:Reconstructs human-readable enrollment details by joining normalized tables.and also entire enrollment.
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade FROM enrollments e JOIN students s ON e.student_id = s.student_id JOIN courses c ON e.course_id = c.course_id;


C2:Maps courses to their respective departmental budgets while retaining courses without an assigned department.
SELECT c.course_name, c.department, d.budget AS department_budget FROM courses c LEFT JOIN departments d ON c.department = d.department_name;

C3:The query will Maps reporting hierarchies within a single employee table,so that the reporting will ulfill the to single employee table .
SELECT emp.first_name || ' ' || emp.last_name AS employee_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name FROM employees emp LEFT JOIN employees mgr ON emp.manager_id = mgr.employee_id;


C4: The this query for of subqueries will Identifies students who are not currently enrolled in any courses without using subqueries.
SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id WHERE e.student_id IS NULL;


C5:The manager consolidation of this query will Consolidates manager information and total employee headcount into a single row per department.
SELECT d.department_name, NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS department_manager, COUNT(emp.employee_id) AS total_employees FROM departments d LEFT JOIN employees mgr ON d.manager_id = mgr.employee_id LEFT JOIN employees emp ON d.department_name = emp.department GROUP BY d.department_id, d.department_name, mgr.first_name, mgr.last_name;

Section D: Subqueries & Dynamic Analysis



D1:Retrieves student names matching a course code using nested subqueries instead of explicitly joining tables.
SELECT first_name || ' ' || last_name AS student_name FROM students WHERE student_id IN ( SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202'));

D2:Identifies courses whose average score exceeds the system-wide baseline.
SELECT c.course_id, c.course_name FROM courses c WHERE (SELECT AVG(e.score) FROM enrollments e WHERE e.course_id = c.course_id) > (SELECT AVG(score)FROM enrollments);


D3:Isolates top earners within each distinct department. and to entire department table.
SELECT e_outer.employee_id, e_outer.first_name || ' ' || e_outer.last_name AS employee_name, e_outer.department, e_outer.salary FROM employees e_outer WHERE e_outer.salary = ( SELECT MAX(e_inner.salary) FROM employees e_inner WHERE e_inner.department = e_outer.department ) ORDER BY e_outer.salary DESC;

D4: This query is  to do Locates inactive courses missing from the active enrollment logs using set operations.
SELECT course_id, course_code, course_name FROM courses WHERE course_id NOT IN (SELECT DISTINCT course_id FROM enrollments);


Section E: Data Definition & Manipulation (DDL/DML)

E1:Extends the students table structure by establishing a foreign key link to assigned employee advisors.
ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);


E2:Applies a 5% compensation adjustment to all employees within a designated department,and also to commit with it.
UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';
COMMIT;


E3:It the to Validates records before executing a permanent removal operation for failing active enrollments.
SELECT enrollment_id,student_id,course_id,grade,score,status FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

Execution Mechanism: Re-uses the exact WHERE clause conditions from the inspection query to ensure only verified rows are permanently purged,to the delete query .
DELETE FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;
COMMIT;
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;



E4:Encapsulates honor student logic into a reusable virtual table object.
CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name,gpa, enrollment_date FROM students WHERE  gpa >= 3.7 ORDER BY  gpa DESC;
SELECT * FROM honor_roll;


Section F: Advanced Analytical Functions


F1:Ranks students relative to peers who enrolled on the exact same date without skipping rank positions on ties.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date, gpa, DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank_in_cohort FROM students ORDER BY enrollment_date ASC, gpa_rank_in_cohort ASC;

SELECT * FROM honor_roll;

Execution Mechanism: PARTITION BY enrollment_date divides the dataset into isolated cohort groups. DENSE_RANK() evaluates gpa DESC within each cohort partition and assigns contiguous integer ranks without gaps on equal values.