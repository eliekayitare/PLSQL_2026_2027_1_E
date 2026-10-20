-- ===================================
-- SECTION A
-- TASK A1: Graded Students Ranking
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON
SELECT 
s.first_name || ' ' || s.last_name AS "full name",
COUNT(e.score) AS Graded_courses_count,
ROUND(AVG(e.score), 1) AS avg_score,
MAX(e.score) AS highest_score,
RANK() OVER (ORDER BY AVG(e.score) DESC) as score_rank
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY score_rank;
-- ===================================
-- SECTION A
-- TASK A2: PL/SQL Course Demand Analysis
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
    v_code          courses.course_code%TYPE;
v_credits       courses.credits%TYPE;
v_enrolled      NUMBER;
v_max           courses.max_students%TYPE;
v_fill_rate     NUMBER;
v_demand_label  VARCHAR2(20);

v_low_count     NUMBER := 0;
v_mod_count     NUMBER := 0;
v_high_count    NUMBER := 0;
BEGIN
FOR i IN 101..115 LOOP
BEGIN
SELECT course_code, credits, max_students 
INTO v_code, v_credits, v_max
FROM courses WHERE course_id = i;

SELECT COUNT(*) INTO v_enrolled 
FROM enrollments WHERE course_id = i;
IF v_max > 0 THEN
v_fill_rate := ROUND((v_enrolled / v_max) * 100, 1);
ELSE
v_fill_rate := 0;
END IF;

           
CASE 
WHEN v_fill_rate < 20 THEN v_demand_label := 'Low Demand'; v_low_count := v_low_count + 1;WHEN v_fill_rate < 50 THEN v_demand_label := 'Moderate Demand'; v_mod_count := v_mod_count + 1;
ELSE v_demand_label := 'High Demand'; v_high_count := v_high_count + 1;
END CASE;

DBMS_OUTPUT.PUT_LINE('Course: ' || v_code || ' | Credits: ' || v_credits || 
' | Enrolled: ' || v_enrolled || '/' || v_max || 
' | Fill Rate: ' || v_fill_rate || '% (' || v_demand_label || ')');
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;
END LOOP;

DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Summary Counts -> Low Demand: ' || v_low_count || 
                         ' | Moderate Demand: ' || v_mod_count || 
                         ' | High Demand: ' || v_high_count);
END;
/

-- ===================================
-- SECTION B
-- TASK B1: Implicit Update and SQL%ROWCOUNT
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================

SET SERVEROUTPUT ON;
BEGIN
UPDATE enrollments 
SET status = 'Completed'
WHERE score IS NOT NULL 
AND course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');

IF SQL%FOUND THEN
DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed.');
ELSE
DBMS_OUTPUT.PUT_LINE('No enrollments updated.');
END IF;

ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/
-- ===================================
-- SECTION B
-- TASK B2: Implicit Delete and SQL%NOTFOUND
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
v_student_id NUMBER := 1050;
v_course_id  NUMBER := 999; -- Test non-existent first
BEGIN
DELETE FROM enrollments 
WHERE student_id = v_student_id AND course_id = v_course_id;
IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed.');
END IF;
ROLLBACK;
v_course_id := 105;
DELETE FROM enrollments 
WHERE student_id = v_student_id AND course_id = v_course_id;

IF SQL%NOTFOUND THEN
DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
ELSE
DBMS_OUTPUT.PUT_LINE('Enrollment removed.');
END IF;
ROLLBACK;
END;
/

-- ===================================
-- SECTION C
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_cohort IS
SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
FROM students
WHERE enrollment_date = DATE '2024-09-01'
ORDER BY gpa DESC;

v_row       c_cohort%ROWTYPE;
v_count     NUMBER := 0;
v_sum_gpa   NUMBER := 0;
BEGIN
OPEN c_cohort;
LOOP
FETCH c_cohort INTO v_row;
EXIT WHEN c_cohort%NOTFOUND;

v_count := v_count + 1;
v_sum_gpa := v_sum_gpa + NVL(v_row.gpa, 0);

DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_row.full_name || ' (' || v_row.student_id || 
') | ' || v_row.email || ' | GPA ' || TO_CHAR(v_row.gpa, '990.0'));
END LOOP;
CLOSE c_cohort;

DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Students in Cohort: ' || v_count);
IF v_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_sum_gpa / v_count, '990.00'));
ELSE
DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: 0.00');
END IF;
END;
/

-- ===================================
-- SECTION C
-- TASK C2: Cursor Attributes (%ISOPEN, %ROWCOUNT, and State Verification)
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================

SET SERVEROUTPUT ON;

DECLARE 
CURSOR employee_cursor IS
SELECT first_name || ' ' || last_name AS full_name, salary 
FROM employees 
ORDER BY salary DESC;
        
v_employee_name VARCHAR2(100);
v_salary        employees.salary%TYPE;
BEGIN
IF employee_cursor%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('Cursor state before open: open');
ELSE
DBMS_OUTPUT.PUT_LINE('Cursor state before open: closed');
END IF;
OPEN employee_cursor;
IF employee_cursor%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('Cursor state after open: open');
ELSE
DBMS_OUTPUT.PUT_LINE('Cursor state after open: closed');
END IF;
    
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Top 5 Earners Roster:');
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
    
LOOP
FETCH employee_cursor INTO v_employee_name, v_salary;
EXIT WHEN employee_cursor%ROWCOUNT > 5 OR employee_cursor%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(employee_cursor%ROWCOUNT || '. ' || 
RPAD(v_employee_name, 25) || ' | Salary: RWF ' || 
TO_CHAR(v_salary, '999,999,999'));
END LOOP;
    
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Final row count value after loop termination: ' || employee_cursor%ROWCOUNT);   
CLOSE employee_cursor;
    
IF NOT employee_cursor%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('Cursor state after close: closed');
END IF;
END;
/

-- ===================================
-- SECTION D
-- TASK D1: Course Roster with Parameterized Cursors
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;

DECLARE

CURSOR courses_cursor(p_course_id NUMBER) IS
SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade 
FROM students s 
JOIN enrollments e ON e.student_id = s.student_id 
WHERE e.course_id = p_course_id 
ORDER BY e.score DESC NULLS LAST;
        
v_course_name     courses.course_name%TYPE;
v_total_students  NUMBER;
v_graded_students NUMBER;
v_sum_score       NUMBER;
v_avg_score       NUMBER;
PROCEDURE print_roster(p_cid NUMBER) IS
BEGIN
SELECT course_name INTO v_course_name FROM courses WHERE course_id = p_cid;
        
DBMS_OUTPUT.PUT_LINE('====================================================');
DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name || ' (ID: ' || p_cid || ')');
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
        
v_total_students  := 0;
v_graded_students := 0;
v_sum_score       := 0;
FOR i IN courses_cursor(p_cid) LOOP
v_total_students := v_total_students + 1;
            
IF i.score IS NOT NULL THEN
v_graded_students := v_graded_students + 1;
v_sum_score       := v_sum_score + i.score;
DBMS_OUTPUT.PUT_LINE(RPAD(i.full_name, 22) || ' | Score: ' || TO_CHAR(i.score, '990.0') || ' | Grade: ' || i.grade);
ELSE
DBMS_OUTPUT.PUT_LINE(RPAD(i.full_name, 22) || ' | Score: Not graded | Grade: N/A');
END IF;
END LOOP;
IF v_total_students = 0 THEN
DBMS_OUTPUT.PUT_LINE('No students enrolled');
ELSE
IF v_graded_students > 0 THEN
v_avg_score := ROUND(v_sum_score / v_graded_students, 1);
ELSE
v_avg_score := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_total_students || 
' | Graded: ' || v_graded_students || 
' | Average Score: ' || TO_CHAR(v_avg_score, '990.0'));
END IF;
END;
BEGIN
print_roster(101);
print_roster(103);
print_roster(110);
END;
/
-- ===================================
-- SECTION D
-- TASK D2: Staff Above Their Department Average
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;

DECLARE 
CURSOR departments_cursor IS
SELECT department_name 
FROM departments 
ORDER BY department_name;
        
CURSOR depart_cursor(p_department VARCHAR2, p_min_salary NUMBER) IS
SELECT first_name || ' ' || last_name AS employee_name, salary 
FROM employees 
WHERE department = p_department 
AND salary > p_min_salary 
ORDER BY salary DESC;

v_dept_avg_salary NUMBER;
v_dept_emp_count  NUMBER;
v_above_count     NUMBER;
v_grand_count     NUMBER := 0;
BEGIN
FOR d IN departments_cursor LOOP

SELECT NVL(AVG(salary), 0), COUNT(employee_id) 
INTO v_dept_avg_salary, v_dept_emp_count  
FROM employees 
WHERE department = d.department_name;

DBMS_OUTPUT.PUT_LINE('====================================================');
DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name || ' | Average Salary: ' || TO_CHAR(ROUND(v_dept_avg_salary, 2), '999,999,999.00'));
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
IF v_dept_emp_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No staff in this department');
ELSE
v_above_count := 0;
            
FOR e IN depart_cursor(d.department_name, v_dept_avg_salary) LOOP
v_above_count := v_above_count + 1;
v_grand_count := v_grand_count + 1;
        
DBMS_OUTPUT.PUT_LINE('.' || RPAD(e.employee_name, 22) || ' | Salary: RWF ' || TO_CHAR(e.salary, '999,999,999') || ' | Above Average: RWF ' || TO_CHAR(e.salary - v_dept_avg_salary, '999,999,999.00'));
END LOOP;
IF v_above_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No staff earning above department average.');
END IF;
END IF;
END LOOP;
    
DBMS_OUTPUT.PUT_LINE('====================================================');
DBMS_OUTPUT.PUT_LINE('Grand total employees listed across all departments: ' || v_grand_count);
END;
/

-- ===================================
-- SECTION E
-- TASK E1: SYS_REFCURSOR Multi-Report Generator
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
rc_reports      SYS_REFCURSOR;
v_report        VARCHAR2(20) := 'HONOURS'; -- Change to 'PROBATION', 'NEW_INTAKE', or 'INVALID' to test

v_student_id    students.student_id%TYPE;
v_full_name     VARCHAR2(100);
v_gpa           students.gpa%TYPE;
v_date          students.enrollment_date%TYPE;
BEGIN
DBMS_OUTPUT.PUT_LINE('Generating Report Type: ' || v_report);
DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');

IF v_report = 'HONOURS' THEN
OPEN rc_reports FOR 
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
ELSIF v_report = 'PROBATION' THEN
OPEN rc_reports FOR 
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN rc_reports FOR 
SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
RETURN;
END IF;

LOOP
FETCH rc_reports INTO v_student_id, v_full_name, v_gpa, v_date;
EXIT WHEN rc_reports%NOTFOUND;

DBMS_OUTPUT.PUT_LINE(rc_reports%ROWCOUNT || '. ID: ' || v_student_id || ' | ' || 
RPAD(v_full_name, 22) || ' | GPA: ' || TO_CHAR(v_gpa, '990.0') || 
' | Enrolled: ' || TO_CHAR(v_date, 'YYYY-MM-DD'));
END LOOP;

DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total Rows in Report: ' || rc_reports%ROWCOUNT);
CLOSE rc_reports;
END;
/

-- ===================================
-- SECTION F
-- TASK F1: Score Curve with FOR UPDATE and WHERE CURRENT OF
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_curve IS
SELECT student_id, score, grade
FROM enrollments
WHERE course_id = 101 AND score < 80 AND score IS NOT NULL
FOR UPDATE OF score, grade;

v_curved_count NUMBER := 0;
v_new_score    NUMBER;
v_new_grade    VARCHAR2(2);
BEGIN
FOR r IN c_curve LOOP
v_new_score := LEAST(r.score + 3, 100);

IF v_new_score >= 90 THEN v_new_grade := 'A';
ELSIF v_new_score >= 80 THEN v_new_grade := 'B';
ELSIF v_new_score >= 70 THEN v_new_grade := 'C';
ELSIF v_new_score >= 60 THEN v_new_grade := 'D';
ELSE v_new_grade := 'F';
END IF;

UPDATE enrollments
SET score = v_new_score, grade = v_new_grade
WHERE CURRENT OF c_curve;

v_curved_count := v_curved_count + 1;
DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || r.score || ' (' || r.grade || 
') -> ' || v_new_score || ' (' || v_new_grade || ')');
END LOOP;

DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);
ROLLBACK;
DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/

-- ===================================
-- SECTION G
-- TASK G1: Computer Science Course Performance Report
-- STUDENT 1: Jean D'Amour NDAGIJIMANA    | ID: 20251SEN017
-- STUDENT 2: Patrick NIYONKURU           | ID: 20251SEN018

-- ===================================
SET SERVEROUTPUT ON;
DECLARE
CURSOR c_cs_courses IS
SELECT course_id, course_code, course_name, instructor, max_students
FROM courses
WHERE department = 'Computer Science'
ORDER BY course_code;

CURSOR c_enrollments (p_cid NUMBER) IS
SELECT s.student_id, s.first_name || ' ' || s.last_name AS full_name, e.score
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
WHERE e.course_id = p_cid;

v_course_rec       c_cs_courses%ROWTYPE;
v_total_courses    NUMBER := 0;
v_max_avg_score    NUMBER := -1;
v_best_course      VARCHAR2(50) := 'N/A';
v_total_below_avg  NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('         COMPUTER SCIENCE DEPARTMENT PERFORMANCE REPORT             ');
DBMS_OUTPUT.PUT_LINE('====================================================================');

OPEN c_cs_courses;
LOOP
FETCH c_cs_courses INTO v_course_rec;
EXIT WHEN c_cs_courses%NOTFOUND;

v_total_courses := v_total_courses + 1;

DECLARE
v_enrolled_count   NUMBER := 0;
v_graded_count     NUMBER := 0;
v_sum_score        NUMBER := 0;
v_min_score        NUMBER := 999;
v_max_score        NUMBER := -1;
v_avg_score        NUMBER := 0;
v_label            VARCHAR2(30);

TYPE t_student_rec IS RECORD (
name  VARCHAR2(100),
score NUMBER
);
TYPE t_student_list IS TABLE OF t_student_rec INDEX BY PLS_INTEGER;
v_students         t_student_list;
v_idx              PLS_INTEGER := 0;
BEGIN

FOR e IN c_enrollments(v_course_rec.course_id) LOOP
v_enrolled_count := v_enrolled_count + 1;

v_idx := v_idx + 1;
v_students(v_idx).name := e.full_name;
v_students(v_idx).score := e.score;

IF e.score IS NOT NULL THEN
v_graded_count := v_graded_count + 1;
v_sum_score := v_sum_score + e.score;
IF e.score < v_min_score THEN v_min_score := e.score; END IF;
IF e.score > v_max_score THEN v_max_score := e.score; END IF; -- Wait, fix variable reference if needed
END IF;
END LOOP;

IF v_graded_count = 0 THEN
v_min_score := 0;
v_max_score := 0;
v_avg_score := 0;
v_label := 'No results yet';
ELSE
v_avg_score := ROUND(v_sum_score / v_graded_count, 2);

CASE 
WHEN v_avg_score >= 85 THEN v_label := 'Strong';
WHEN v_avg_score >= 75 THEN v_label := 'Satisfactory';
ELSE v_label := 'Needs Attention';
END CASE;

IF v_avg_score > v_max_avg_score THEN
v_max_avg_score := v_avg_score;
v_best_course := v_course_rec.course_code || ' - ' || v_course_rec.course_name;
END IF;
END IF;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course_rec.instructor || 
' | Enrolled: ' || v_enrolled_count || '/' || v_course_rec.max_students || 
' | Graded: ' || v_graded_count);
IF v_graded_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Scores -> Min: ' || v_min_score || ' | Max: ' || v_max_score || 
' | Avg: ' || TO_CHAR(v_avg_score, '990.00') || ' | Status: ' || v_label);
ELSE
DBMS_OUTPUT.PUT_LINE('Scores -> No graded enrollments | Status: ' || v_label);
END IF;

DBMS_OUTPUT.PUT_LINE('Students Scoring Below Course Average (' || TO_CHAR(v_avg_score, '990.00') || '):');
DECLARE
v_below_found BOOLEAN := FALSE;
BEGIN
FOR i IN 1..v_students.COUNT LOOP
IF v_students(i).score IS NOT NULL AND v_students(i).score < v_avg_score THEN
DBMS_OUTPUT.PUT_LINE('   - ' || v_students(i).name || ' (Score: ' || v_students(i).score || ')');
v_below_found := TRUE;
v_total_below_avg := v_total_below_avg + 1;
END IF;
END LOOP;
IF NOT v_below_found THEN
DBMS_OUTPUT.PUT_LINE('   (None)');
END IF;
END;
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
END;
END LOOP;
CLOSE c_cs_courses;
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('SUMMARY REPORT');
DBMS_OUTPUT.PUT_LINE('Total CS Courses Processed: ' || v_total_courses);
DBMS_OUTPUT.PUT_LINE('Course with Highest Average Score: ' || v_best_course || ' (Avg: ' || TO_CHAR(v_max_avg_score, '990.00') || ')');
DBMS_OUTPUT.PUT_LINE('Total Below-Average Students Found Across All CS Courses: ' || v_total_below_avg);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/