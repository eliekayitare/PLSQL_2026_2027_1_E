--phase 0: Setup and SQL Baseline

-- SCRIPT: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
--AUTHOR: IRANZI FIDELE | ID: 29604

SET SERVEROUTPUT ON;
SET LINESIZE 200;
-- 0.1 The Log Table and Sequence
-- Create sequence starting at 1

CREATE SEQUENCE registrar_log_seq 
    START WITH 1 
    INCREMENT BY 1;

-- Create the REGISTRAR_LOG table with the specified columns and CHECK constraint
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

--===================================================
--0.2: SQL baseline (recap of SQL)

-- Baseline Query 1: Capacity overview for every course ordered by fill rate descending

SELECT c.course_code, c.course_name, c.max_students, 
       NVL(e_active.active_count, 0) AS active_enrollments,
       (c.max_students - NVL(e_active.active_count, 0)) AS seats_left,
       ROUND(NVL(e_active.active_count, 0) * 100.0 / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;

-- Baseline Query 2: GPA check for students whose stored GPA differs from rule R7 by more than 0.5

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5
ORDER BY s.student_id;

-- Baseline Query 3: Students waiting for grades with the number of ungraded courses using EXISTS

SELECT s.student_id, s.first_name, s.last_name, 
       (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);


---Phase 1: Helper Functions

-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- AUTHOR: IRANZI FIDELE | ID: 29604

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) 
RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END fn_letter_grade;
/
------ Function to return the student's full name or 'Unknown student' if ID does not exist
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student given their ID
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 - First and last name; 'Unknown student' if ID does not exist
-- Rules   : None

CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END fn_student_name;
/
----- Function to calculate max students minus active enrollments, or NULL if course doesn't exist
-- FUNCTION: fn_seats_left
-- Purpose : Calculates remaining capacity in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER - max_students minus Active enrollments; NULL if course missing
-- Rules   : R3

CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE) 
RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END fn_seats_left;
/

-- Function to calculate average of graded scores to 2 decimal places, or NULL if nothing graded
-- FUNCTION: fn_student_average
-- Purpose : Computes the average of a student's graded scores rounded to 2 decimals
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER - Average score; NULL if nothing is graded
-- Rules   : R7 (part)

CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
    RETURN v_avg;
END fn_student_average;
/

------ Function to check enrollment rules and return 'OK' or the first failing rule message
-- FUNCTION: fn_can_enroll
-- Purpose : Checks if a student is eligible to enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK' or the first validation error code
-- Rules   : R1, R2, R3, R4

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status       students.status%TYPE;
    v_dummy        NUMBER;
    v_course_code  courses.course_code%TYPE;
    v_gpa          students.gpa%TYPE;
    v_seats        NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status != 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    BEGIN
        SELECT 1 INTO v_dummy FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
        RETURN 'ALREADY ENROLLED';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF SUBSTR(v_course_code, 3, 1) = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/
-- SELECT statement calling each helper function on real rows inside SQL

SELECT 
    c.course_code, 
    c.course_name, 
    fn_seats_left(c.course_id) AS seats_remaining,
    fn_letter_grade(85) AS sample_grade,
    fn_student_name(1001) AS sample_student,
    fn_student_average(1001) AS sample_average
FROM courses c
WHERE ROWNUM <= 5;

 ----- Phase 2:Core Procedures

--2.1-- PROCEDURE: pr_log_action
-- Purpose: Records actions in REGISTRAR_LOG
-- Parameters:
--   p_action IN
--   p_student_id IN
--   p_course_id IN DEFAULT NULL
--   p_details IN DEFAULT NULL
-- Returns: Nothing
-- Rules: R8
-- AUTHOR: IRANZI FIDELE | ID: 29604
-- ===========================================
SET SERVEROUTPUT ON;
SET LINESIZE 200;

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
END pr_log_action;
/

-- ===========================================
--2.2-- PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5
-- Parameters: p_score IN OUT NUMBER
-- Returns: Modified score through p_score
-- Rules: R5
-- ===========================================
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
 p_score := ROUND(p_score * 2) / 2;

END;
/


 SET SERVEROUTPUT ON;

-- ===========================================
--2.3-- PROCEDURE: pr_enroll_student
-- Purpose: Enrolls a student in a course
-- Parameters:
-- p_student_id IN
-- p_course_id IN                        
-- p_message OUT VARCHAR2
-- Returns: Enrollment result message
-- Rules: R1, R2, R3, R4, R8

-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN enrollments.student_id%TYPE,
    p_course_id  IN enrollments.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check_result VARCHAR2(100);
    v_student_name VARCHAR2(100);
    v_course_code  VARCHAR2(20);

BEGIN
    -- Check if enrollment is allowed using fn_can_enroll
    v_check_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_check_result = 'OK' THEN
        -- Insert the new active enrollment
 INSERT INTO enrollments (
 enrollment_id,student_id,course_id,enrollment_date,status, score,grade)
            
VALUES (
 enrollment_seq.NEXTVAL,p_student_id,p_course_id,SYSDATE,'Active',NULL,NULL);
            
        -- Fetch student name and course code for the message
v_student_name := fn_student_name(p_student_id);
        
SELECT course_code INTO v_course_code 
FROM courses 
WHERE course_id = p_course_id;

        -- Log successful enrollment
 pr_log_action(
 p_action     => 'ENROLL',
 p_student_id => p_student_id,
p_course_id  => p_course_id,
p_details    => 'Enrolled successfully');
        

        -- Build success message
 p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;

 ELSE
        -- Log rejected enrollment with reason in details
 pr_log_action(
 p_action     => 'ENROLL_REJECTED',
 p_student_id => p_student_id,
 p_course_id  => p_course_id,
p_details    => v_check_result);
        

        -- Build rejection message
p_message := 'Rejected: ' || v_check_result;
 END IF;
END pr_enroll_student;
/


-- ===========================================
--2.4-- PROCEDURE: pr_enroll_student
-- Purpose: Attempts to enroll a student in a course by validating business rules via fn_can_enroll
-- Parameters:
--   p_student_id IN enrollments.student_id%TYPE
--   p_course_id  IN enrollments.course_id%TYPE
--   p_message    OUT VARCHAR2
-- Returns: Success or rejection message through OUT parameter
-- Rules: R1, R2, R3, R4, R8, R9
-- ===========================================
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_old_score   enrollments.score%TYPE;
    v_new_score   enrollments.score%TYPE := p_score;
    v_new_grade   enrollments.grade%TYPE;
    v_student_id  enrollments.student_id%TYPE;
    v_course_id   enrollments.course_id%TYPE;
    v_count       NUMBER;
BEGIN
    -- 1. Check if score is within valid range (0 to 100) (R5)
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Score out of range (0-100)'
        );
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    -- 2. Check if enrollment exists
    SELECT COUNT(*) 
    INTO v_count 
    FROM enrollments 
    WHERE enrollment_id = p_enrollment_id;

    IF v_count = 0 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Enrollment ID not found'
        );
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;

    -- 3. Fetch existing enrollment details
    SELECT score, student_id, course_id
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- 4. Round the score using pr_round_score (R5)
    pr_round_score(v_new_score);

    -- 5. Determine letter grade using fn_letter_grade (R6)
    v_new_grade := fn_letter_grade(v_new_score);

    -- 6. Update the enrollment record
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_new_grade
    WHERE enrollment_id = p_enrollment_id;

    -- 7. Log successful score recording (R8)
    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'Old score: ' || NVL(TO_CHAR(v_old_score), 'None') || ', New score: ' || v_new_score || ' (' || v_new_grade || ')'
    );

    -- 8. Set success message
    p_message := 'Score saved: ' || v_new_score || ' (' || v_new_grade || ')';
END pr_record_score;
/

SET SERVEROUTPUT ON;

-- ===========================================
--2.5 PROCEDURE: pr_record_score
-- Purpose: Records or updates a score for an enrollment, validates range, rounds score, assigns grade, and logs the action
-- Parameters:
--   p_enrollment_id IN enrollments.enrollment_id%TYPE
--   p_score         IN enrollments.score%TYPE
--   p_message       OUT VARCHAR2
-- Returns: Success or rejection message through OUT parameter
-- Rules: R5, R6, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg         NUMBER;
    v_current_gpa students.gpa%TYPE;
BEGIN
    -- Get current stored GPA
    SELECT gpa INTO v_current_gpa FROM students WHERE student_id = p_student_id;
    p_old_gpa := v_current_gpa; -- Assigned directly to OUT parameter p_old_gpa

    -- Get student average from helper function
    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        -- If student has no graded course, return current GPA and nothing changes
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;

    -- Compute new GPA (R7: average/25, rounded to 2 decimals, max 4.00)
    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);

    -- If GPA changes, update STUDENTS and log 'GPA_UPDATE'
    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'None') || ', New GPA: ' || p_new_gpa
        );
    END IF;
END pr_recalculate_gpa;
/



 
 

 
 
 
 
 
 
 
 
 
