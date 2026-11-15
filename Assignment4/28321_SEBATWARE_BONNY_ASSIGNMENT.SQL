--===============================================================================================
--    NAME:SEBATWARE BONNY ID: 28321 ASSIGNMENT 4
--===============================================================================================

-- ----------------------------------------------------------------------------------------------
-- 0.1 The log Table and sequence 
-- ----------------------------------------------------------------------------------------------

CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1;

CREATE TABLE REGISTRAR_LOG(
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT chk_registrar_action CHECK (action IN('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))

);

-- ----------------------------------------------------------------------------------------------
-- 0.2 SQL BaseLine Queries
-- ----------------------------------------------------------------------------------------------
-- QUERY 1: Capacity Over View
-- It shows all courses, active enrollments, seats left and fill rate percentage. The courses are ordered by fill rate percentage in descending order.
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND((COUNT(CASE WHEN e.status = 'Active' THEN 1 END) / c.max_students) * 100, 1) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY 
    c.course_code, 
    c.course_name, 
    c.max_students
ORDER BY fill_rate_percent DESC NULLS LAST;

--QUERY 2: Student GPA Check
 --Basing on R7
SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY 
    s.student_id, 
    s.first_name, 
    s.last_name, 
    s.gpa
HAVING ABS(NVL(s.gpa, 0) - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)) > 0.5;

-- QUERY 3: Waiting for grades
-- Student with atleast one ungraded course, using subquery instead of joins
SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    (SELECT COUNT(*) 
     FROM enrollments e 
     WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);


-- ==============================================================================================
-- PHASE 1: HELPER FUNCTIONS
-- ==============================================================================================

-- ==============================================================================
-- FUNCTION: fn_letter_grade
-- Purpose: converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns: VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules  : R6
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER)
RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN
        RETURN 'A';
    ELSIF p_score >= 80 THEN
        RETURN 'B';
    ELSIF p_score >= 70 THEN
        RETURN 'C';
    ELSIF p_score >= 60 THEN
        RETURN 'D';
    ELSE
        RETURN 'F';
    END IF;
END;
/

-- ==============================================================================
-- FUNCTION: fn_student_name
-- Purpose: returns the student's full name
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: VARCHAR2 (first and last name), or 'Unknown student'
-- Rules  : None specific
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(150);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;
    
    RETURN v_full_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ==============================================================================
-- FUNCTION: fn_seats_left
-- Purpose: calculates remaining capacity in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER (max_students - active enrollments), or NULL if not found
-- Rules  : R3
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
  
    SELECT max_students INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

 
    SELECT COUNT(*) INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ==============================================================================
-- FUNCTION: fn_student_average
-- Purpose: calculates the average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: NUMBER (average score, 2 decimal places), or NULL
-- Rules  : R7
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
   
    SELECT ROUND(AVG(score), 2) INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id;
    
    RETURN v_average;
END fn_student_average;
/
-- ==============================================================================
-- FUNCTION: fn_seats_left
-- Purpose: calculates remaining capacity in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER (max_students - active enrollments), or NULL if not found
-- Rules  : R3
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    SELECT max_students INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*) INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/


-- ==============================================================================
-- FUNCTION: fn_can_enroll
-- Purpose: validates if a student is allowed to enroll in a course
-- Params : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- Returns: VARCHAR2 ('OK' or the first failure reason)
-- Rules  : R1, R2, R3, R4
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_enrollment_count NUMBER;
    v_seats_left NUMBER;
    v_course_level CHAR(1);
BEGIN
   
    BEGIN
        SELECT status, NVL(gpa, 0) INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    
    IF v_student_status != 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

   
    BEGIN
        SELECT course_code INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_enrollment_count
    FROM enrollments
    WHERE student_id = p_student_id AND course_id = p_course_id;
    
    IF v_enrollment_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    v_seats_left := fn_seats_left(p_course_id);
    IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    v_course_level := REGEXP_SUBSTR(v_course_code, '[0-9]');
    IF v_course_level = '5' AND v_student_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- ==============================================================================
-- Test Query
-- Purpose: Calls each function at least once on real rows to prove they work in SQL
-- ==============================================================================
SELECT 
    fn_student_name(e.student_id) AS student_name,
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    e.score,
    fn_letter_grade(e.score) AS grade,
    fn_student_average(e.student_id) AS student_avg,
    fn_can_enroll(e.student_id, c.course_id) AS enrollment_check
FROM enrollments e
JOIN courses c ON e.course_id = c.course_id
FETCH FIRST 10 ROWS ONLY;
-- The Result is documented in PDF REPORT

-- ==============================================================================
-- 03_procedures.sql
-- Phase 2: Core Procedures
-- ==============================================================================

-- ==============================================================================
-- PROCEDURE: pr_log_action
-- Purpose: Records registrar activities into the log table
-- Params : p_action IN, p_student_id IN, p_course_id IN, p_details IN
-- Rules  : R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO REGISTRAR_LOG (
        log_id, action, student_id, course_id, details
    ) VALUES (
        REGISTRAR_LOG_SEQ.NEXTVAL, p_action, p_student_id, p_course_id, p_details
    );
END pr_log_action;
/

-- ==============================================================================
-- PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Rules  : R5
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- for Testing Block we can use 

SET SERVEROUTPUT ON;
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Test 87.3 rounded to: ' || v_test_score);
END;
/

-- The OutPut will be : Test 87.3 rounded to: 87.5

-- ==============================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose: Enrolls a student in a course if rules allow
-- Params : p_student_id IN, p_course_id IN, p_message OUT
-- Rules  : R1, R2, R3, R4, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_enroll_check VARCHAR2(50);
    v_student_name VARCHAR2(150);
    v_course_code  courses.course_code%TYPE;
BEGIN
   
    v_enroll_check := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_enroll_check = 'OK' THEN
        
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, enrollment_date, status, score, grade
        ) VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), 'Active', NULL, NULL
        );
        
      
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        pr_log_action('ENROLL', p_student_id, p_course_id, NULL);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_enroll_check);
        p_message := 'Rejected: ' || v_enroll_check;
    END IF;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_record_score
-- Purpose: Updates an enrollment with a rounded score and letter grade
-- Params : p_enrollment_id IN, p_score IN, p_message OUT
-- Rules  : R5, R6, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_rounded_score NUMBER := p_score;
    v_letter_grade  VARCHAR2(1);
    v_student_id    students.student_id%TYPE;
    v_course_id     courses.course_id%TYPE;
    v_old_score     NUMBER;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged';
        
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id 
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
            pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' out of range');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;
        RETURN;
    END IF;
    BEGIN
        SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; 
    END;

        pr_round_score(v_rounded_score);
    v_letter_grade := fn_letter_grade(v_rounded_score);

    
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_letter_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id, 'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New: ' || v_rounded_score);
        p_message := 'Score saved: ' || v_rounded_score || ' (' || v_letter_grade || ')';
    END IF;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose: Updates student GPA based on graded enrollments
-- Params : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules  : R7, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_average_score NUMBER;
    v_calculated_gpa NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa 
    FROM students 
    WHERE student_id = p_student_id;

    v_average_score := fn_student_average(p_student_id);

    IF v_average_score IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    v_calculated_gpa := LEAST(ROUND(v_average_score / 25, 2), 4.00);
    p_new_gpa := v_calculated_gpa;

    IF NVL(p_old_gpa, -1) != v_calculated_gpa THEN
        UPDATE students 
        SET gpa = v_calculated_gpa 
        WHERE student_id = p_student_id;
        
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ', New: ' || v_calculated_gpa);
    END IF;
END;
/

-- ==============================================================================
-- 04_batch_and_reports.sql
-- Phase 3: Batch Processing and Reports with Cursors
-- ==============================================================================

-- ==============================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Bulk recalculates GPAs for active students meeting grading thresholds
-- Params : p_min_graded IN (default 1), p_changed OUT, p_unchanged OUT
-- Rules  : Cursor FOR loop
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

 
    FOR rec_student IN (
        SELECT s.student_id
        FROM students s
        LEFT JOIN enrollments e ON s.student_id = e.student_id AND e.score IS NOT NULL
        WHERE s.status = 'Active'
        GROUP BY s.student_id
        HAVING COUNT(e.score) >= p_min_graded
    ) LOOP
        
        pr_recalculate_gpa(rec_student.student_id, v_old_gpa, v_new_gpa);
        
        IF NVL(v_old_gpa, -1) != v_new_gpa THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_course_report
-- Purpose: Generates a department-level grading and enrollment capacity report
-- Params : p_department IN (default NULL for all departments)
-- Rules  : Explicit outer cursor, parameterized inner cursor, CASE counting
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE p_department IS NULL OR department = p_department;
        
    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;
    
   
    CURSOR c_enrollments (p_cid NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_cid AND score IS NOT NULL;
        
    v_seats_left NUMBER;
    v_num_graded NUMBER;
    v_sum_score  NUMBER;
    v_avg_score  NUMBER;
    

    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    
   
    v_tot_courses NUMBER := 0;
    v_tot_graded  NUMBER := 0;
    v_tot_a NUMBER := 0; 
    v_tot_b NUMBER := 0; 
    v_tot_c NUMBER := 0; 
    v_tot_d NUMBER := 0;
    v_tot_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE('====================================================');

    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor;
        EXIT WHEN c_courses%NOTFOUND;
        
        v_tot_courses := v_tot_courses + 1;
        v_seats_left := fn_seats_left(v_course_id);
        
        v_num_graded := 0; 
        v_sum_score := 0;
        v_a := 0; v_b := 0; 
        v_c := 0; v_d := 0;
        v_f := 0;
        
       
        FOR rec_enroll IN c_enrollments(v_course_id) LOOP
            v_num_graded := v_num_graded + 1;
            v_tot_graded := v_tot_graded + 1;
            v_sum_score := v_sum_score + rec_enroll.score;
            
          
            CASE fn_letter_grade(rec_enroll.score)
                WHEN 'A' THEN v_a := v_a + 1; v_tot_a := v_tot_a + 1;
                WHEN 'B' THEN v_b := v_b + 1; v_tot_b := v_tot_b + 1;
                WHEN 'C' THEN v_c := v_c + 1; v_tot_c := v_tot_c + 1;
                WHEN 'D' THEN v_d := v_d + 1; v_tot_d := v_tot_d + 1;
                WHEN 'F' THEN v_f := v_f + 1; v_tot_f := v_tot_f + 1;
                ELSE NULL;
            END CASE;
        END LOOP;
        
        IF v_num_graded > 0 THEN
            v_avg_score := ROUND(v_sum_score / v_num_graded, 2);
        ELSE
            v_avg_score := 0;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE(v_course_code || ' - ' || v_course_name || ' (Instructor: ' || v_instructor || ')');
        DBMS_OUTPUT.PUT_LINE('  Capacity   : Seats Left: ' || NVL(TO_CHAR(v_seats_left), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('  Performance: Graded: ' || v_num_graded || ' | Avg Score: ' || v_avg_score);
        DBMS_OUTPUT.PUT_LINE('  Grades     : A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------');
        
    END LOOP;
    CLOSE c_courses;
    
    
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTALS');
    DBMS_OUTPUT.PUT_LINE('Total Courses: ' || v_tot_courses || ' | Total Graded: ' || v_tot_graded);
    DBMS_OUTPUT.PUT_LINE('Total Grades : A:' || v_tot_a || ' B:' || v_tot_b || ' C:' || v_tot_c || ' D:' || v_tot_d || ' F:' || v_tot_f);
    DBMS_OUTPUT.PUT_LINE('====================================================');
END;
/


-- ==============================================================================
-- Test Executions
-- Author: SEBATWARE BONNY ID: 28321
-- ==============================================================================
SET SERVEROUTPUT ON;

DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    -- 1. Call pr_recalculate_all_gpas with default notation
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA Default Run -> Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);
    
    -- 2. Call pr_recalculate_all_gpas with named notation (p_min_graded => 3)
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('GPA Threshold 3 Run -> Changed: ' || v_changed || ', Unchanged: ' || v_unchanged);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 3. Call pr_course_report with positional notation
    pr_course_report('Computer Science');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 4. Call pr_course_report with named notation
    pr_course_report(p_department => 'English');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    
    -- 5. Call pr_course_report with no argument
    pr_course_report();
END;
/

-- NOTE: I DOCUMENTED THE RESULT IN MY PDF REPORT








