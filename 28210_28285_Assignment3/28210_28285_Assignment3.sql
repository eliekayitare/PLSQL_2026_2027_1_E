SET SERVEROUTPUT ON;

-- ==========================================
-- SECTION A: Recap of Previous Chapters
-- ==========================================

-- ==========================================
-- TASK A1: SQL Query for Students with Avg >= 85
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
SELECT s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS avg_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (ORDER BY AVG(e.score) DESC) AS student_rank
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.first_name, s.last_name, s.student_id
HAVING AVG(e.score) >= 85
ORDER BY student_rank;

-- ==========================================
-- TASK A2: Course Fill Rate using Numeric FOR Loop
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    v_course_code courses.course_code%TYPE;
    v_credits courses.credits%TYPE;
    v_enrolled NUMBER;
    v_max NUMBER;
    v_fill_rate NUMBER;
    v_demand VARCHAR2(20);
    v_low NUMBER := 0;
    v_mod NUMBER := 0;
    v_high NUMBER := 0;
BEGIN
    FOR i IN 101..115 LOOP
        SELECT course_code, credits, max_students INTO v_course_code, v_credits, v_max FROM courses WHERE course_id = i;
        SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = i;
        
        IF v_max > 0 THEN
            v_fill_rate := ROUND((v_enrolled / v_max) * 100, 1);
        ELSE
            v_fill_rate := 0;
        END IF;

        CASE
            WHEN v_fill_rate < 20 THEN v_demand := 'Low Demand';
            WHEN v_fill_rate >= 20 AND v_fill_rate < 50 THEN v_demand := 'Moderate Demand';
            ELSE v_demand := 'High Demand';
        END CASE;

        IF v_demand = 'Low Demand' THEN v_low := v_low + 1;
        ELSIF v_demand = 'Moderate Demand' THEN v_mod := v_mod + 1;
        ELSE v_high := v_high + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code || ' | Credits: ' || v_credits || ' | Enrolled: ' || v_enrolled || ' | Fill Rate: ' || v_fill_rate || '% | ' || v_demand);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low || ' | Moderate: ' || v_mod || ' | High Demand: ' || v_high);
END;
/


-- ==========================================
-- SECTION B: Implicit Cursors
-- ==========================================

-- ==========================================
-- TASK B1: Implicit Cursor Attributes
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    v_rows NUMBER;
BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (SELECT course_id FROM courses WHERE department = 'Mathematics');
      
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;
      
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ==========================================
-- TASK B2: SQL%NOTFOUND
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
-- For v_course_id = 999
DECLARE
    v_student_id NUMBER := 1050;
    v_course_id NUMBER := 999; 
BEGIN
    DELETE FROM enrollments WHERE student_id = v_student_id AND course_id = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
      
    ROLLBACK;
END;
/

-- For v_course_id = 105
DECLARE
    v_student_id NUMBER := 1050;
    v_course_id NUMBER := 105; 
BEGIN
    DELETE FROM enrollments WHERE student_id = v_student_id AND course_id = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
      
    ROLLBACK;
END;
/
-- Comment: SQL%ISOPEN always returns FALSE for implicit cursors because Oracle
-- automatically opens and closes them around the execution of a DML statement.


-- ==========================================
-- SECTION C: Explicit Cursors and Cursor Attributes
-- ==========================================

-- ==========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    CURSOR c_students IS
        SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;
        
    v_student c_students%ROWTYPE;
    v_total_students NUMBER := 0;
    v_gpa_sum NUMBER := 0;
BEGIN
    OPEN c_students;
    LOOP
        FETCH c_students INTO v_student;
        EXIT WHEN c_students%NOTFOUND;
        
        v_total_students := v_total_students + 1;
        v_gpa_sum := v_gpa_sum + v_student.gpa;
        
        DBMS_OUTPUT.PUT_LINE(c_students%ROWCOUNT || '. ' || v_student.full_name || ' (' || v_student.student_id || ') | ' || v_student.email || ' | GPA ' || v_student.gpa);
    END LOOP;
      
    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Total Students in Cohort: ' || v_total_students);
    IF v_total_students > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || ROUND(v_gpa_sum / v_total_students, 2));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: N/A');
    END IF;
      
    CLOSE c_students;
END;
/

-- ==========================================
-- TASK C2: Cursor Attributes %ISOPEN and %ROWCOUNT
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    CURSOR c_emp IS SELECT first_name || ' ' || last_name AS name, salary FROM employees ORDER BY salary DESC;
    v_emp c_emp%ROWTYPE;
BEGIN
    IF NOT c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is CLOSED before opening.');
    END IF;
      
    OPEN c_emp;
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is OPEN.');
    END IF;

    LOOP
        FETCH c_emp INTO v_emp;
        EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.name || ' - ' || v_emp.salary);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total rows fetched: ' || c_emp%ROWCOUNT);
    CLOSE c_emp;
    IF NOT c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is CLOSED after closing.');
    END IF;
END;
/
-- Comment: %ROWCOUNT after the loop is not the total number of employees because
-- the EXIT WHEN condition stopped the loop after fetching only 5 rows.


-- ==========================================
-- SECTION D: Cursor FOR Loops and Cursors with Parameters
-- ==========================================

-- ==========================================
-- TASK D1: Cursor FOR Loop with Parameter
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    CURSOR c_roster(p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS name, e.score, e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
      
    v_course_name courses.course_name%TYPE;
    v_total NUMBER := 0;
    v_graded NUMBER := 0;
    v_sum_score NUMBER := 0;
BEGIN
    FOR i IN 101..110 LOOP
        IF i = 101 OR i = 103 OR i = 110 THEN
            SELECT course_name INTO v_course_name FROM courses WHERE course_id = i;
            DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
            v_total := 0; v_graded := 0; v_sum_score := 0;
              
            FOR rec IN c_roster(i) LOOP
                v_total := v_total + 1;
                IF rec.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_sum_score := v_sum_score + rec.score;
                    DBMS_OUTPUT.PUT_LINE('  ' || rec.name || ' - ' || rec.score || ' (' || rec.grade || ')');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('  ' || rec.name || ' - Not graded');
                END IF;
            END LOOP;

            IF v_total = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No students enrolled');
            ELSE
                DBMS_OUTPUT.PUT_LINE('  Total: ' || v_total || ' | Graded: ' || v_graded || ' | Avg: ' || ROUND(v_sum_score/NULLIF(v_graded,0), 1));
            END IF;
            DBMS_OUTPUT.PUT_LINE('---');
        END IF;
    END LOOP;
END;
/

-- ==========================================
-- TASK D2: Nested Cursor FOR Loops with Parameters
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    CURSOR c_dept IS SELECT department_name FROM departments;
    CURSOR c_emp(p_dept VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name || ' ' || last_name AS name, salary
        FROM employees
        WHERE department = p_dept AND salary > p_min_salary
        ORDER BY salary DESC;
      
    v_avg_salary NUMBER;
    v_total_emp NUMBER := 0;
BEGIN
    FOR dept IN c_dept LOOP
        SELECT AVG(salary) INTO v_avg_salary FROM employees WHERE department = dept.department_name;
          
        IF v_avg_salary IS NULL THEN
            DBMS_OUTPUT.PUT_LINE(dept.department_name || ': No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE(dept.department_name || ' (Avg: ' || ROUND(v_avg_salary, 2) || ')');
            FOR emp IN c_emp(dept.department_name, v_avg_salary) LOOP
                v_total_emp := v_total_emp + 1;
                DBMS_OUTPUT.PUT_LINE('  ' || emp.name || ' - ' || emp.salary || ' (Above avg by ' || ROUND(emp.salary - v_avg_salary, 2) || ')');
            END LOOP;
        END IF;
        DBMS_OUTPUT.PUT_LINE('---');
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_total_emp);
END;
/


-- ==========================================
-- SECTION E: Cursor Variables
-- ==========================================

-- ==========================================
-- TASK E1: SYS_REFCURSOR for Multiple Reports
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
-- Test Case 1: Honours Report
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS';
    v_student_id students.student_id%TYPE;
    v_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enr_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_cursor%ISOPEN THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_name, v_gpa, v_enr_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_name || ' | GPA: ' || v_gpa || ' | Enrolled: ' || v_enr_date);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- Test Case 2: Probation Report
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'PROBATION'; 
    v_student_id students.student_id%TYPE;
    v_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enr_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_cursor%ISOPEN THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_name, v_gpa, v_enr_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_name || ' | GPA: ' || v_gpa || ' | Enrolled: ' || v_enr_date);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- Test Case 3: New Intake Report
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'NEW_INTAKE'; 
    v_student_id students.student_id%TYPE;
    v_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enr_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_cursor%ISOPEN THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_name, v_gpa, v_enr_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_name || ' | GPA: ' || v_gpa || ' | Enrolled: ' || v_enr_date);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/

-- Test Case 4: Unknown/Else Report Type
DECLARE
    v_cursor SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'SOMETHING_ELSE'; 
    v_student_id students.student_id%TYPE;
    v_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enr_date students.enrollment_date%TYPE;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE gpa < 3.0 ORDER BY gpa ASC;
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date FROM students WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    IF v_cursor%ISOPEN THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_name, v_gpa, v_enr_date;
            EXIT WHEN v_cursor%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' || v_name || ' | GPA: ' || v_gpa || ' | Enrolled: ' || v_enr_date);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
        CLOSE v_cursor;
    END IF;
END;
/


-- ==========================================
-- SECTION F: FOR UPDATE and WHERE CURRENT OF
-- ==========================================

-- ==========================================
-- TASK F1: Score Curve with FOR UPDATE
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
SET SERVEROUTPUT ON;
DECLARE
    CURSOR c_curve IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101 AND score IS NOT NULL AND score < 80
        FOR UPDATE OF score, grade;
      
    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_count NUMBER := 0;
BEGIN
    FOR rec IN c_curve LOOP
        v_new_score := rec.score + 3;
        IF v_new_score > 100 THEN v_new_score := 100; END IF;

        IF v_new_score >= 90 THEN v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN v_new_grade := 'D';
        ELSE v_new_grade := 'F';
        END IF;

        UPDATE enrollments
        SET score = v_new_score, grade = v_new_grade
        WHERE CURRENT OF c_curve;

        DBMS_OUTPUT.PUT_LINE('Student ' || rec.student_id || ': ' || rec.score || ' (' || rec.grade || ') -> ' || v_new_score || ' (' || v_new_grade || ')');
        v_count := v_count + 1;
    END LOOP;
      
    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_count);
    ROLLBACK;
END;
/
-- Comment: FOR UPDATE locks the selected rows so no other user can modify them
-- while we are processing them. The locks are released when the transaction is committed or rolled back.


-- ==========================================
-- SECTION G: Combined Challenge
-- ==========================================

-- ==========================================
-- TASK G1: Computer Science Course Performance Report
-- Student 1: IZERE UMWALI Christa | ID: 28285
-- Student 2: RWANGABWOBA IGIRANEZA Marie Paul | ID: 28210
-- ==========================================
DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses WHERE department = 'Computer Science' ORDER BY course_code;
    
    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS name, e.score
        FROM enrollments e JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;
    
    v_course_rec c_courses%ROWTYPE;
    v_graded NUMBER; v_min NUMBER; v_max NUMBER; v_avg NUMBER;
    v_label VARCHAR2(20); v_below_avg NUMBER; v_enrolled NUMBER;
    v_total_courses NUMBER := 0; v_total_below NUMBER := 0;
    v_best_course VARCHAR2(100) := ''; v_best_avg NUMBER := 0;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_rec;
        EXIT WHEN c_courses%NOTFOUND;
        
        v_graded := 0; v_min := 999; v_max := 0; v_avg := 0; v_below_avg := 0; v_enrolled := 0;
        
        FOR enr IN c_enrollments(v_course_rec.course_id) LOOP
            v_enrolled := v_enrolled + 1;
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1; v_avg := v_avg + enr.score;
                IF enr.score < v_min THEN v_min := enr.score; END IF;
                IF enr.score > v_max THEN v_max := enr.score; END IF;
            END IF;
        END LOOP;
        
        IF v_graded > 0 THEN
            v_avg := v_avg / v_graded;
            CASE
                WHEN v_avg >= 85 THEN v_label := 'Strong';
                WHEN v_avg >= 75 THEN v_label := 'Satisfactory';
                ELSE v_label := 'Needs Attention';
            END CASE;
        ELSE
            v_label := 'No results yet'; v_min := 0; v_max := 0; v_avg := 0;
        END IF;
        
        -- Print Course Header first (Clean Top-to-Bottom Flow)
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('  Instructor: ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_enrolled || '/' || v_course_rec.max_students || ' | Graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('  Min: ' || v_min || ' | Max: ' || v_max || ' | Avg: ' || ROUND(v_avg, 1) || ' | ' || v_label);
        
        -- Print Below-Average Students Detail
        DBMS_OUTPUT.PUT('  Below average students: ');
        IF v_graded > 0 THEN
            FOR enr IN c_enrollments(v_course_rec.course_id) LOOP
                IF enr.score IS NOT NULL AND enr.score < v_avg THEN
                    DBMS_OUTPUT.PUT(enr.name || ' | ');
                    v_below_avg := v_below_avg + 1;
                END IF;
            END LOOP;
            IF v_below_avg = 0 THEN DBMS_OUTPUT.PUT('None'); END IF;
            DBMS_OUTPUT.PUT_LINE('');
        ELSE
            DBMS_OUTPUT.PUT_LINE('N/A (No graded results)');
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('---');
        
        v_total_courses := v_total_courses + 1;
        v_total_below := v_total_below + v_below_avg;
        IF v_avg > v_best_avg THEN v_best_avg := v_avg; v_best_course := v_course_rec.course_code || ' - ' || v_course_rec.course_name; END IF;
    END LOOP;
    CLOSE c_courses;
    
    DBMS_OUTPUT.PUT_LINE('================ SUMMARY ================');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_best_course || ' (Avg: ' || ROUND(v_best_avg, 1) || ')');
    DBMS_OUTPUT.PUT_LINE('Total below-average students: ' || v_total_below);
END;
/