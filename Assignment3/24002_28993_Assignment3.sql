-- ========================================================
-- TASK A1: Plain SQL Query for Student Performance Ranking
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ========================================================
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses_count,
    ROUND(AVG(e.score), 1) AS avg_score,
    MAX(e.score) AS max_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
FROM STUDENTS s
JOIN ENROLLMENTS e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY rank;

-- ==========================================
-- TASK A2: PL/SQL Fundamentals (no cursors)
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- =========================================
SET SERVEROUTPUT ON;

DECLARE
    v_course_code  COURSES.course_code%TYPE;
    v_credits      COURSES.credits%TYPE;
    v_max_students COURSES.max_students%TYPE;
    v_enrolled     NUMBER;
    v_fill_rate    NUMBER;
    v_label        VARCHAR2(20);
    
    v_low_count    NUMBER := 0;
    v_mod_count    NUMBER := 0;
    v_high_count   NUMBER := 0;
BEGIN
    FOR i IN 101..115 LOOP
        SELECT course_code, credits, max_students
        INTO v_course_code, v_credits, v_max_students
        FROM COURSES
        WHERE course_id = i;
        
        SELECT COUNT(*)
        INTO v_enrolled
        FROM ENROLLMENTS
        WHERE course_id = i;
        
        v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
        
        CASE 
            WHEN v_fill_rate < 20 THEN
                v_label := 'Low Demand';
            WHEN v_fill_rate >= 20 AND v_fill_rate < 50 THEN
                v_label := 'Moderate Demand';
            ELSE
                v_label := 'High Demand';
        END CASE;
        
        IF v_label = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_label = 'Moderate Demand' THEN
            v_mod_count := v_mod_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('Course: ' || RPAD(v_course_code, 8) || 
                             ' | Credits: ' || v_credits || 
                             ' | Enrolled: ' || LPAD(v_enrolled, 2) || 
                             ' | Fill Rate: ' || LPAD(TO_CHAR(v_fill_rate, '990.0'), 6) || '% ' ||
                             ' | Demand: ' || v_label);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand: ' || v_mod_count);
    DBMS_OUTPUT.PUT_LINE('High Demand: ' || v_high_count);
END;
/

-- ========================================================
-- TASK B1: Implicit Cursor - SQL%ROWCOUNT and SQL%FOUND
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ========================================================
SET SERVEROUTPUT ON;

BEGIN
    UPDATE ENROLLMENTS
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id 
          FROM COURSES 
          WHERE department = 'Mathematics'
      );
      
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;
    
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
    -- Note: COMMIT would permanently update status = 'Completed' in the ENROLLMENTS table.
END;
/

-- =========================================
-- TASK B2: Implicit Cursor - SQL%NOTFOUND
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- =========================================
-- Comment Explanation: SQL%ISOPEN always returns FALSE for implicit cursors because Oracle automatically opens, 
-- executes, and closes implicit cursors immediately within the single SQL statement execution.

-- Test 1: student_id = 1050, course_id = 999 (Change variables for Test 2: 1050 and 105)
SET SERVEROUTPUT ON;

DECLARE
    v_student_id ENROLLMENTS.student_id%TYPE := 1050;
    v_course_id  ENROLLMENTS.course_id%TYPE := 999;
BEGIN
    DELETE FROM ENROLLMENTS
    WHERE student_id = v_student_id
      AND course_id = v_course_id;
      
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' 
        || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;
    
    ROLLBACK;
END;
/

-- ===============================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ===============================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_cohort IS
        SELECT student_id, first_name || ' ' || last_name AS full_name, email, gpa
        FROM STUDENTS
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;
        
    v_student_rec c_cohort%ROWTYPE;
    v_count       NUMBER := 0;
    v_total_gpa   NUMBER := 0;
    v_avg_gpa     NUMBER := 0;
BEGIN
    OPEN c_cohort;
    LOOP
        FETCH c_cohort INTO v_student_rec;
        EXIT WHEN c_cohort%NOTFOUND;
        
        v_count := v_count + 1;
        v_total_gpa := v_total_gpa + v_student_rec.gpa;
        
        DBMS_OUTPUT.PUT_LINE(v_count || '. ' || v_student_rec.full_name || 
                             ' (' || v_student_rec.student_id || ') | ' || 
                             v_student_rec.email || ' | GPA ' || 
                             TO_CHAR(v_student_rec.gpa, '0.0'));
    END LOOP;
    CLOSE c_cohort;
    
    IF v_count > 0 THEN
        v_avg_gpa := ROUND(v_total_gpa / v_count, 2);
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || v_avg_gpa);
EXCEPTION
    WHEN OTHERS THEN
        IF c_cohort%ISOPEN THEN
            CLOSE c_cohort;
        END IF;
        RAISE;
END;
/

-- =====================================================
-- TASK C2: Cursor Attributes (%ISOPEN and %ROWCOUNT)
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- =====================================================
-- Comment Explanation: %ROWCOUNT after the loop is 5 because the loop explicit exit condition stopped fetching 
-- once 5 rows were fetched, rather than reading all rows in the EMPLOYEES table.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_emp IS
        SELECT employee_id, first_name || ' ' || last_name AS full_name, salary
        FROM EMPLOYEES
        ORDER BY salary DESC;
        
    v_emp_rec c_emp%ROWTYPE;
BEGIN
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('State before OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('State before OPEN: CLOSED');
    END IF;
    
    OPEN c_emp;
    
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('State after OPEN: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('State after OPEN: CLOSED');
    END IF;
    
    LOOP
        FETCH c_emp INTO v_emp_rec;
        EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;
        
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp_rec.full_name || 
                             ' | Salary: $' || TO_CHAR(v_emp_rec.salary, '999,999.00'));
                             
        EXIT WHEN c_emp%ROWCOUNT = 5;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Value of %ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
    
    CLOSE c_emp;
    
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('State after CLOSE: OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('State after CLOSE: CLOSED');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        IF c_emp%ISOPEN THEN
            CLOSE c_emp;
        END IF;
        RAISE;
END;
/

-- ================================================
-- TASK D1: Course Roster with Parameterized Cursor
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ================================================
SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_roster (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
        FROM ENROLLMENTS e
        JOIN STUDENTS s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
        
    v_course_name COURSES.course_name%TYPE;
    v_courses     SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST(101, 103, 110);
    
    v_total_students NUMBER;
    v_graded_count   NUMBER;
    v_score_sum      NUMBER;
    v_avg_score      NUMBER;
BEGIN
    FOR i IN 1..v_courses.COUNT LOOP
        BEGIN
            SELECT course_name INTO v_course_name 
            FROM COURSES 
            WHERE course_id = v_courses(i);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_name := 'Unknown Course';
        END;
        
        DBMS_OUTPUT.PUT_LINE('=== Roster for Course ' || v_courses(i) || ': ' || v_course_name || ' ===');
        
        v_total_students := 0;
        v_graded_count   := 0;
        v_score_sum      := 0;
        
        FOR r IN c_roster(v_courses(i)) LOOP
            v_total_students := v_total_students + 1;
            
            IF r.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + r.score;
                DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 25) || 
                                     ' | Score: ' || LPAD(TO_CHAR(r.score, '990.0'), 6) || 
                                     ' | Grade: ' || r.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.full_name, 25) || 
                                     ' | Score: Not graded | Grade: N/A');
            END IF;
        END LOOP;
        
        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No students enrolled');
        ELSE
            IF v_graded_count > 0 THEN
                v_avg_score := ROUND(v_score_sum / v_graded_count, 1);
            ELSE
                v_avg_score := 0;
            END IF;
            DBMS_OUTPUT.PUT_LINE('  Enrolled: ' || v_total_students || 
                                 ' | Graded: ' || v_graded_count || 
                                 ' | Avg Graded Score: ' || v_avg_score);
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
    END LOOP;
END;
/

-- ==============================================
-- TASK D2: Staff Above Their Department Average
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- =============================================
SET SERVEROUTPUT ON;


DECLARE
    CURSOR c_depts IS
        SELECT department_name
        FROM DEPARTMENTS
        ORDER BY department_name;
        
    CURSOR c_above_avg (p_dept_name VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM EMPLOYEES
        WHERE department = p_dept_name
          AND salary > p_min_salary
        ORDER BY salary DESC;
        
    v_dept_avg       NUMBER;
    v_dept_emp_cnt   NUMBER;
    v_above_cnt      NUMBER;
    v_total_listed   NUMBER := 0;
BEGIN
    FOR d IN c_depts LOOP
        SELECT COUNT(*), NVL(AVG(salary), 0)
        INTO v_dept_emp_cnt, v_dept_avg
        FROM EMPLOYEES
        WHERE department = d.department_name;
        
        DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name || 
                             ' (Avg Salary: $' || TO_CHAR(v_dept_avg, '999,999.00') || ')');
                             
        IF v_dept_emp_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  No staff in this department');
        ELSE
            v_above_cnt := 0;
            FOR e IN c_above_avg(d.department_name, v_dept_avg) LOOP
                v_above_cnt := v_above_cnt + 1;
                v_total_listed := v_total_listed + 1;
                DBMS_OUTPUT.PUT_LINE('  - ' || RPAD(e.full_name, 25) || 
                                     ' | Salary: $' || TO_CHAR(e.salary, '999,999.00') || 
                                     ' | Above Avg By: $' || TO_CHAR(e.salary - v_dept_avg, '999,999.00'));
            END LOOP;
            
            IF v_above_cnt = 0 THEN
                DBMS_OUTPUT.PUT_LINE('  - No employees earn above average in this department');
            END IF;
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Total employees listed across all departments: ' || v_total_listed);
END;
/

-- ======================================
-- TASK E1: One Cursor, Three Reports
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ======================================
-- Run this block for each report type by changing v_report to 'HONOURS', 'PROBATION', 'NEW_INTAKE', or 'INVALID'
SET SERVEROUTPUT ON;

DECLARE
    c_ref SYS_REFCURSOR;
    v_report VARCHAR2(20) := 'HONOURS'; -- Options: 'HONOURS', 'PROBATION', 'NEW_INTAKE', 'INVALID'
    
    v_student_id   STUDENTS.student_id%TYPE;
    v_full_name    VARCHAR2(100);
    v_gpa          STUDENTS.gpa%TYPE;
    v_enroll_date  STUDENTS.enrollment_date%TYPE;
    
    v_count NUMBER := 0;
BEGIN
    IF v_report = 'HONOURS' THEN
        OPEN c_ref FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM STUDENTS
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
            
    ELSIF v_report = 'PROBATION' THEN
        OPEN c_ref FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM STUDENTS
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
            
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN c_ref FOR
            SELECT student_id, first_name || ' ' || last_name, gpa, enrollment_date
            FROM STUDENTS
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;
            
    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
        RETURN;
    END IF;
    
    LOOP
        FETCH c_ref INTO v_student_id, v_full_name, v_gpa, v_enroll_date;
        EXIT WHEN c_ref%NOTFOUND;
        
        DBMS_OUTPUT.PUT_LINE('ID: ' || v_student_id || 
                             ' | Name: ' || RPAD(v_full_name, 25) || 
                             ' | GPA: ' || TO_CHAR(v_gpa, '0.00') || 
                             ' | Enrolled: ' || TO_CHAR(v_enroll_date, 'YYYY-MM-DD'));
    END LOOP;
    
    v_count := c_ref%ROWCOUNT;
    CLOSE c_ref;
    
    DBMS_OUTPUT.PUT_LINE('Total Rows Fetched: ' || v_count);
EXCEPTION
    WHEN OTHERS THEN
        IF c_ref%ISOPEN THEN
            CLOSE c_ref;
        END IF;
        RAISE;
END;
/

-- ======================================================
-- TASK F1: Score Curve for Introduction to Programming
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- ======================================================
-- Comment Explanation: 
-- 1. FOR UPDATE protects against concurrent transactions altering or deleting the fetched rows while being processed.
-- 2. Row locks are released ONLY when a COMMIT or ROLLBACK is issued, not when the cursor is closed.

SET SERVEROUTPUT ON;

DECLARE
    CURSOR c_curve IS
        SELECT student_id, score, grade
        FROM ENROLLMENTS
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;
        
    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_curved_count NUMBER := 0;
BEGIN
    FOR r IN c_curve LOOP
        v_new_score := LEAST(r.score + 3, 100);
        
        IF v_new_score >= 90 THEN
            v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN
            v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN
            v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN
            v_new_grade := 'D';
        ELSE
            v_new_grade := 'F';
        END IF;
        
        UPDATE ENROLLMENTS
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_curve;
        
        v_curved_count := v_curved_count + 1;
        
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || 
                             TO_CHAR(r.score, '990.0') || ' (' || r.grade || ') -> ' || 
                             TO_CHAR(v_new_score, '990.0') || ' (' || v_new_grade || ')');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_curved_count);
    
    ROLLBACK;
    -- Note: COMMIT would permanently save the updated scores and recalculated grades to the database.
END;
/

-- =========================================================================
-- TASK G1: Combined Challenge - Computer Science Course Performance Report
-- Student: Senga Samuel Beni  ID: 24002
-- Student: Barahira Shimwa Organ ID: 28993
-- =========================================================================
SET SERVEROUTPUT ON;

DECLARE
   
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM COURSES
        WHERE department = 'Computer Science'
        ORDER BY course_code;
        
  
    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score
        FROM ENROLLMENTS e
        JOIN STUDENTS s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;
        
    v_course_rec c_cs_courses%ROWTYPE;
    
    
    v_enrolled_cnt NUMBER;
    v_graded_cnt   NUMBER;
    v_min_score    NUMBER;
    v_max_score    NUMBER;
    v_sum_score    NUMBER;
    v_avg_score    NUMBER;
    v_label        VARCHAR2(20);
    

    v_courses_processed NUMBER := 0;
    v_highest_avg       NUMBER := -1;
    v_best_course_code  VARCHAR2(10) := 'None';
    v_total_below_avg   NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('         COMPUTER SCIENCE DEPARTMENT PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    
    OPEN c_cs_courses;
    LOOP
        FETCH c_cs_courses INTO v_course_rec;
        EXIT WHEN c_cs_courses%NOTFOUND;
        
        v_courses_processed := v_courses_processed + 1;
        
        v_enrolled_cnt := 0;
        v_graded_cnt   := 0;
        v_min_score    := 999;
        v_max_score    := -1;
        v_sum_score    := 0;
        v_avg_score    := NULL;
        
        
        FOR e IN c_enrollments(v_course_rec.course_id) LOOP
            v_enrolled_cnt := v_enrolled_cnt + 1;
            IF e.score IS NOT NULL THEN
                v_graded_cnt := v_graded_cnt + 1;
                v_sum_score := v_sum_score + e.score;
                IF e.score < v_min_score THEN v_min_score := e.score; END IF;
                IF e.score > v_max_score THEN v_max_score := e.score; END IF;
            END IF;
        END LOOP; 
        
      
        IF v_graded_cnt = 0 THEN
            v_label := 'No results yet';
        ELSE
            v_avg_score := ROUND(v_sum_score / v_graded_cnt, 2);
            
            CASE 
                WHEN v_avg_score >= 85 THEN
                    v_label := 'Strong';
                WHEN v_avg_score >= 75 THEN
                    v_label := 'Satisfactory';
                ELSE
                    v_label := 'Needs Attention';
            END CASE;
            
            IF v_avg_score > v_highest_avg THEN
                v_highest_avg := v_avg_score;
                v_best_course_code := v_course_rec.course_code;
            END IF;
        END IF;
        
      
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_rec.course_code || ' - ' || v_course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('Enrollment: ' || v_enrolled_cnt || ' / ' || v_course_rec.max_students ||
                             ' | Graded: ' || v_graded_cnt);
                             
        IF v_graded_cnt > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Scores -> Min: ' || v_min_score || 
                                 ' | Max: ' || v_max_score || 
                                 ' | Avg: ' || v_avg_score || 
                                 ' | Label: ' || v_label);
                                 
           
            DBMS_OUTPUT.PUT_LINE('Students scoring below average (' || v_avg_score || '):');
            FOR e IN c_enrollments(v_course_rec.course_id) LOOP
                IF e.score IS NOT NULL AND e.score < v_avg_score THEN
                    DBMS_OUTPUT.PUT_LINE('   * ' || RPAD(e.full_name, 25) || ' (Score: ' || e.score || ')');
                    v_total_below_avg := v_total_below_avg + 1;
                END IF;
            END LOOP; -- Line 102: END LOOP (NOT END FOR)
        ELSE
            DBMS_OUTPUT.PUT_LINE('Status: ' || v_label);
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    END LOOP;
    CLOSE c_cs_courses;
    
    -- Print overall summary report
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('SUMMARY REPORT');
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('Total CS Courses Processed      : ' || v_courses_processed);
    DBMS_OUTPUT.PUT_LINE('Course with Highest Avg Score   : ' || v_best_course_code || ' (' || v_highest_avg || ')');
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students    : ' || v_total_below_avg);
    DBMS_OUTPUT.PUT_LINE('================================================================================');
EXCEPTION
    WHEN OTHERS THEN
        IF c_cs_courses%ISOPEN THEN
            CLOSE c_cs_courses;
        END IF;
        RAISE;
END;
/