-- ============================================================
-- Student Name: Daddy Muhire
-- Student ID:   29637
-- File:         29637_daddy_Muhire_assignment1.sql
-- Course:       INSY 8311 - Database Development with PL/SQL
-- Assignment:   Assignment 1: SQL Mastery
-- ============================================================

-- Section A
SELECT first_name, last_name, email FROM STUDENTS WHERE gpa >= 3.5 ORDER BY gpa DESC;

SELECT course_name, course_code, instructor FROM COURSES WHERE department = 'Computer Science' AND credits = 4;

SELECT first_name, last_name, gpa, CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 THEN 'Good' ELSE 'Probation' END AS standing FROM STUDENTS;

SELECT first_name, last_name, enrollment_date FROM STUDENTS WHERE email LIKE '%@email.com' AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD') ORDER BY enrollment_date;

-- Section B
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS avg_salary FROM EMPLOYEES e JOIN DEPARTMENTS d ON e.department = d.department_name GROUP BY d.department_name ORDER BY avg_salary DESC;

SELECT c.course_name, COUNT(e.enrollment_id) AS student_count FROM COURSES c LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name ORDER BY student_count DESC;

SELECT c.course_name, COUNT(e.enrollment_id) AS total_enrollments FROM COURSES c JOIN ENROLLMENTS e ON c.course_id = e.course_id GROUP BY c.course_id, c.course_name HAVING COUNT(e.enrollment_id) > 5;

SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS avg_score FROM STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id WHERE e.score IS NOT NULL GROUP BY s.student_id, s.first_name, s.last_name;

SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa FROM STUDENTS;

-- Section C
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade FROM ENROLLMENTS e JOIN STUDENTS s ON e.student_id = s.student_id JOIN COURSES c ON e.course_id = c.course_id;

SELECT c.course_name, d.budget FROM COURSES c LEFT JOIN DEPARTMENTS d ON c.department = d.department_name;

SELECT e.first_name || ' ' || e.last_name AS employee_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name FROM EMPLOYEES e LEFT JOIN EMPLOYEES m ON e.manager_id = m.employee_id;

SELECT s.first_name, s.last_name FROM STUDENTS s LEFT JOIN ENROLLMENTS e ON s.student_id = e.student_id WHERE e.enrollment_id IS NULL;

SELECT d.department_name, m.first_name || ' ' || m.last_name AS manager_name, COUNT(e.employee_id) AS total_employees FROM DEPARTMENTS d LEFT JOIN EMPLOYEES m ON d.manager_id = m.employee_id LEFT JOIN EMPLOYEES e ON d.department_name = e.department GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;

-- Section D
SELECT first_name, last_name FROM STUDENTS WHERE student_id IN (SELECT student_id FROM ENROLLMENTS WHERE course_id = (SELECT course_id FROM COURSES WHERE course_code = 'CS202'));

SELECT course_name FROM COURSES c WHERE (SELECT AVG(score) FROM ENROLLMENTS e WHERE e.course_id = c.course_id) > (SELECT AVG(score) FROM ENROLLMENTS);

SELECT first_name, last_name, department, salary FROM EMPLOYEES e1 WHERE salary = (SELECT MAX(salary) FROM EMPLOYEES e2 WHERE e2.department = e1.department);

SELECT course_name FROM COURSES WHERE course_id NOT IN (SELECT DISTINCT course_id FROM ENROLLMENTS WHERE course_id IS NOT NULL);

-- Section E
ALTER TABLE STUDENTS ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES EMPLOYEES(employee_id);

UPDATE EMPLOYEES SET salary = salary * 1.05 WHERE department = 'Engineering';

SELECT * FROM ENROLLMENTS WHERE status = 'Active' AND grade = 'C' AND score < 73;

DELETE FROM ENROLLMENTS WHERE status = 'Active' AND grade = 'C' AND score < 73;

CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM STUDENTS WHERE gpa >= 3.7 ORDER BY gpa DESC;

SELECT * FROM honor_roll;

-- Section F
SELECT first_name || ' ' || last_name AS full_name, enrollment_date, gpa, RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank FROM STUDENTS;
