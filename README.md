NAMES: CYOMORO BRUCE 
Reg:29843 
SQL Assignment4:Query Logic and Explanations.


Setup and SQL Baseline : 01_setup_and_baseline.sql
The Explanation for for the execution of  01_setup_and_baseline.sql through my work.

My Explanation: To comply with  every administrative action such as successful enrollments, rejected enrollment attempts, score submissions, score rejections, and GPA modifications must be recorded immutably alongside the database user (USER) and timestamp (SYSDATE). A dedicated sequence (REGISTRAR_LOG_SEQ) starts at 1 and increments automatically to provide unique primary keys (log_id) for every audit row. A strict CHECK constraint is placed on the action column ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE') to prevent invalid audit event types from entering the system.
This Query will: Sets up REGISTRAR_LOG table, sequence, and baseline SQL queries
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE REGISTRAR_LOG CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE REGISTRAR_LOG_SEQ';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE
);
CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1 INCREMENT BY 1 NOCACHE;
-- 0.2 SQL Baseline Queries (This will Run and save also the outputs)
-- Query 1: Capacity Overview
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e.active_count, 0) AS active_enrollments,
    c.max_students - NVL(e.active_count, 0) AS seats_left,
    ROUND((NVL(e.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    select course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;
-- Query 2: GPA Check (Discrepancy > 0.5)
WITH calculated_gpas AS (
    SELECT 
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa AS stored_gpa,
        ROUND(AVG(en.score) / 25, 2) AS calc_gpa
    FROM students s
    JOIN enrollments en ON s.student_id = en.student_id
    WHERE en.score IS NOT NULL
    GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
)
SELECT 
    student_id,
    first_name,
    last_name,
    stored_gpa,
    calc_gpa,
    ABS(stored_gpa - calc_gpa) AS discrepancy
FROM calculated_gpas
WHERE ABS(stored_gpa - calc_gpa) > 0.5
ORDER BY discrepancy DESC;
-- Query 3: This will Waiting for Grades 
SELECT 
    s.student_id,
    s.first_name || ' ' || last_name AS student_name,
    (SELECT COUNT(*) FROM enrollments en WHERE en.student_id = s.student_id AND en.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments en 
    WHERE en.student_id = s.student_id AND en.score IS NULL
);






Query : 02_functions.sql
This Query will : This will be able to Creates the 5 helper functions for the Registrar Module.

My Explanation: Phase 1 implements five core read-only helper functions (fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, and fn_can_enroll) under strict read-only semantics to validate student status, prerequisites, and seat limits without modifying data. Returning descriptive text strings (such as 'OK', 'COURSE FULL', or 'GPA TOO LOW') enables these functions to be queried directly inside SQL statements.

 1, fn_letter_grade
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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
END fn_letter_grade;
/
-- 2. fn_student_name in the databse 
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name 
    INTO v_name 
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/
-- 3. fn_seats_left in the database 
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max 
    FROM courses 
    WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_active 
    FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/
-- 4. fn_student_average in the database 
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) 
    INTO v_avg 
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_student_average;
/
-- 5. fn_can_enroll in the  database 
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status    students.status%TYPE;
    v_count     NUMBER;
    v_course_ex NUMBER;
    v_code      courses.course_code%TYPE;
    v_gpa       students.gpa%TYPE;
BEGIN
 -- This Check if the Student Exists & Status in database
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa 
        FROM students 
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;
    
    -- Check Course Exists in the database 
    BEGIN
        SELECT course_code INTO v_code 
        FROM courses 
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;
    
    -- Checking  Already Enrolled in the database 
    SELECT COUNT(*) INTO v_count 
    FROM enrollments 
    WHERE student_id = p_student_id AND course_id = p_course_id AND status = 'Active';
    
    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;
    
    -- Checking the Course Full (using fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
    -- Check GPA for 500-level courses (this will be first digit is 5)
    IF SUBSTR(v_code, 3, 1) = '5' OR SUBSTR(v_code, -3, 1) = '5' THEN 
        IF NVL(v_gpa, 0) < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;
    
    RETURN 'OK';
END fn_can_enroll;
/
-- SELECT test statement proving helper functions work in SQL
SELECT 
    c.course_code,
    fn_seats_left(c.course_id) AS seats_available,
    fn_letter_grade(85) AS sample_grade
FROM courses c 
WHERE ROWNUM <= 3;
SELECT 
    c.course_code,
    fn_seats_left(c.course_id) AS seats_left,
    fn_letter_grade(88) AS test_letter_grade,
    fn_student_name(1001) AS test_student_name,
    fn_student_average(1001) AS test_student_avg,
    fn_can_enroll(1001, c.course_id) AS test_can_enroll
FROM courses c
WHERE ROWNUM = 1;



Query: 03_procedures.sql
This Query will : Create core procedures (logging, rounding, enrollment, grading, GPA)
2.1 pr_log_action

My Explanation: Implements all core transactional procedures (pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, and pr_recalculate_gpa) to handle data mutations. They enforce university rules, perform score rounding to the nearest 0.5, detect missing records using %ROWCOUNT, and route every single event through centralized auditing via pr_log_action while strictly adhering to no internal commits/rollbacks.

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO REGISTRAR_LOG (log_id, action, student_id, course_id, details)
    VALUES (REGISTRAR_LOG_SEQ.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/
-- 2.2 pr_round_score
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/
-- 2.3 pr_enroll_student
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
) IS
    v_check VARCHAR2(100);
    v_name  VARCHAR2(100);
    v_code  VARCHAR2(20);
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    v_name  := fn_student_name(p_student_id);
    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
        p_message := 'Enrolled: ' || v_name || ' in ' || v_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Rejected: ' || SQLERRM;
END pr_enroll_student;
/
-- 2.4 pr_record_score
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score      NUMBER := p_score;
    v_old_score  NUMBER;
    v_student_id NUMBER;
    v_course_id  NUMBER;
    v_grade      VARCHAR2(2);
BEGIN
    IF v_score < 0 OR v_score > 100 THEN
        SELECT student_id, course_id INTO v_student_id, v_course_id 
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
        
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score out of range: ' || p_score);
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;
    
    -- Get old score & IDs
    SELECT student_id, course_id, score 
    INTO v_student_id, v_course_id, v_old_score 
    FROM enrollments 
    WHERE enrollment_id = p_enrollment_id;
    
    -- Round score
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);
    
    UPDATE enrollments
    SET score = v_score, grade = v_grade
    WHERE enrollment_id = p_enrollment_id;
    
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;
    
    pr_log_action('SCORE', v_student_id, v_course_id, 'Score changed from ' || NVL(TO_CHAR(v_old_score), 'NONE') || ' to ' || v_score);
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected, enrollment not found';
END pr_record_score;

/
-- 2.5 pr_recalculate_gpa
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_avg  NUMBER;
    v_calc NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    
    v_avg := fn_student_average(p_student_id);
    
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;
    
    v_calc := ROUND(v_avg / 25, 2);
    IF v_calc > 4.00 THEN
        v_calc := 4.00;
    END IF;
    
    p_new_gpa := v_calc;
    
    IF p_old_gpa <> p_new_gpa THEN
        UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa);
    END IF;
END pr_recalculate_gpa;
/

Query: 04_batch_and_reports.sql
This Query will: Batch GPA recalculation and course report generation with cursors.
My Explanation: Phase 3 implements cursor-based batch GPA maintenance (pr_recalculate_all_gpas) using explicit loops and formatted department course reporting (pr_course_report) utilizing nested cursors and CASE expressions to compute department stats and grade distributions.
3.1 pr_recalculate_all_gpas
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old NUMBER;
    v_new NUMBER;
    v_graded_count NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;
    FOR r IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        SELECT COUNT(*) INTO v_graded_count 
        FROM enrollments 
        WHERE student_id = r.student_id AND score IS NOT NULL;
        
        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(r.student_id, v_old, v_new);
            IF v_old <> v_new THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;

/
-- 3.2 pr_course_report (Corrected for DEPARTMENT column)
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE p_department IS NULL OR department = p_department;
        
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score FROM enrollments WHERE course_id = cp_course_id;
        
    v_seats     NUMBER;
    v_graded    NUMBER;
    v_total_scr NUMBER;
    v_avg_scr   NUMBER;
    v_a         NUMBER;
    v_b         NUMBER;
    v_c         NUMBER;
    v_d         NUMBER;
    v_f         NUMBER;
    v_dept_tot  NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 10) || RPAD('Course Name', 25) || RPAD('Instructor', 18) || RPAD('Seats', 8) || RPAD('Graded', 8) || RPAD('Avg Score', 10));
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 85, '-'));
    
    FOR crs IN c_courses LOOP
        v_seats := fn_seats_left(crs.course_id);
        v_graded := 0;
        v_total_scr := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        
        FOR enr IN c_enrollments(crs.course_id) LOOP
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_scr := v_total_scr + enr.score;
                
                IF enr.score >= 90 THEN v_a := v_a + 1;
                ELSIF enr.score >= 80 THEN v_b := v_b + 1;
                ELSIF enr.score >= 70 THEN v_c := v_c + 1;
                ELSIF enr.score >= 60 THEN v_d := v_d + 1;
                ELSE v_f := v_f + 1;
                END IF;
            END IF;
        END LOOP;
        
        IF v_graded > 0 THEN
            v_avg_scr := ROUND(v_total_scr / v_graded, 2);
        ELSE
            v_avg_scr := 0;
        END IF;
        
        v_dept_tot := v_dept_tot + 1;
        
        DBMS_OUTPUT.PUT_LINE(
            RPAD(crs.course_code, 10) || 
            RPAD(crs.course_name, 25) || 
            RPAD(NVL(crs.instructor, 'TBA'), 18) || 
            RPAD(TO_CHAR(v_seats), 8) || 
            RPAD(TO_CHAR(v_graded), 8) || 
            RPAD(TO_CHAR(v_avg_scr), 10)
        );
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 85, '-'));
    DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_tot);
END pr_course_report;
/



SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- ALL COURSES REPORT ---');
    pr_course_report(NULL);
END;
/


Query: 05_registration_day_test.sql
This Query will: Registration Day integration test script with rollback`
SET SERVEROUTPUT ON;

My Explanation: Executes a comprehensive integration test suite simulating a high-traffic registration day inside a single transactional anonymous block. It sets up test conditions (suspending students, reducing course capacities), processes enrollment requests and scoring actions, validates GPA recalculations, and finishes with a mandatory ROLLBACK to ensure the database returns to its clean initial state.

BEGIN
    -- Step 1: Test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    COMMIT; -- temporary commit for setup condition if needed, or keep in txn
END;
/

DECLARE
    v_msg VARCHAR2(200);
    v_old NUMBER;
    v_new NUMBER;
    v_enr_id NUMBER;
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STEP 2: ENROLLMENT REQUESTS ===');
    
    -- Process 7 requests using cursor loop over dual union all
    FOR r IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.sid, r.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: SCORES ===');
    
    -- Find enrollment_id for 1010 in 103
    BEGIN
        SELECT enrollment_id INTO v_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103 AND ROWNUM = 1;
        pr_record_score(v_enr_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment for 1010 in 103 not found.');
    END;
    
    -- Score enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    -- Score 105 for enrollment 5
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    -- Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA RECALCULATION ===');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old || ' -> ' || v_new);
    
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || v_old || ' -> ' || v_new);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: COURSE REPORT (Computer Science) ===');
    pr_course_report('Computer Science');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 6: VERIFICATION LOGS ===');
    FOR log_rec IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action) LOOP
        DBMS_OUTPUT.PUT_LINE(log_rec.action || ': ' || log_rec.cnt);
    END LOOP;
    
    -- Step 7: Clean up (Rollback test transaction)
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 7: ROLLED BACK SUCCESSFULLY ===');
END;
/




