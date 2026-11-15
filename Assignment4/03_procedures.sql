-- ============================================================================
-- SCRIPT  : 03_procedures.sql
-- PURPOSE : Phase 2 - Core Procedures for AUCA Registrar Module
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose  : inserts one audit record into REGISTRAR_LOG
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules    : R8
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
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
        details,
        logged_by,
        logged_at
    ) VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds score to nearest 0.5 and returns via same parameter
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : validates and enrolls a student in a course or logs rejection
-- Params   : p_student_id IN students.student_id%TYPE
--            p_course_id  IN courses.course_id%TYPE
--            p_message    OUT VARCHAR2
-- Rules    : R1, R2, R3, R4, R8
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_check       VARCHAR2(50);
    v_student_name VARCHAR2(105);
    v_course_code  courses.course_code%TYPE;
BEGIN
    -- Check eligibility using fn_can_enroll
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
        -- Insert new active enrollment
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            grade,
            score
        ) VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            TRUNC(SYSDATE),
            'Active',
            NULL,
            NULL
        );

        -- Log successful enrollment
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');

        -- Retrieve name and code for return message
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        -- Log rejected enrollment with reason in details
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);

        p_message := 'Rejected: ' || v_check;
    END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds, and saves score and letter grade for an enrollment
-- Params   : p_enrollment_id IN enrollments.enrollment_id%TYPE
--            p_score         IN NUMBER
--            p_message       OUT VARCHAR2
-- Rules    : R5, R6, R8
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_old_score     enrollments.score%TYPE;
    v_rounded_score NUMBER;
    v_grade         VARCHAR2(2);
    v_details       VARCHAR2(400);
BEGIN
    -- Rule R5: Reject score outside 0 to 100
    IF p_score < 0 OR p_score > 100 THEN
        -- Retrieve student/course info if enrollment exists
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_student_id := NULL;
                v_course_id  := NULL;
        END;

        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' outside range 0-100');
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    -- Round score using pr_round_score
    v_rounded_score := p_score;
    pr_round_score(v_rounded_score);

    -- Compute letter grade using fn_letter_grade
    v_grade := fn_letter_grade(v_rounded_score);

    -- Retrieve old score, student_id, and course_id
    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; -- Will be detected by SQL%ROWCOUNT below
    END;

    -- Update enrollment record
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Check if enrollment existed
    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID ' || p_enrollment_id || ' not found');
        p_message := 'Rejected, enrollment not found';
    ELSE
        v_details := 'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New score: ' || v_rounded_score;
        pr_log_action('SCORE', v_student_id, v_course_id, v_details);
        p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates and updates student GPA using Rule R7
-- Params   : p_student_id IN students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
-- Rules    : R7, R8
-- Author   : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_current_gpa students.gpa%TYPE;
    v_avg_score   NUMBER;
    v_calc_gpa    students.gpa%TYPE;
    v_details     VARCHAR2(400);
BEGIN
    -- Retrieve current GPA
    SELECT gpa
    INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Get average of graded scores using fn_student_average
    v_avg_score := fn_student_average(p_student_id);

    -- If no graded course, both OUT parameters return current GPA and nothing changes
    IF v_avg_score IS NULL THEN
        p_old_gpa := v_current_gpa;
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;

    -- Rule R7: GPA = average / 25, rounded to 2 decimal places, max 4.00
    v_calc_gpa := LEAST(ROUND(v_avg_score / 25.0, 2), 4.00);
    p_old_gpa  := v_current_gpa;
    p_new_gpa  := v_calc_gpa;

    -- If GPA changes, update STUDENTS table and log GPA_UPDATE
    IF v_calc_gpa <> v_current_gpa OR v_current_gpa IS NULL THEN
        UPDATE students
        SET gpa = v_calc_gpa
        WHERE student_id = p_student_id;

        v_details := 'Old GPA: ' || TO_CHAR(v_current_gpa, 'FM990.00') || ', New GPA: ' || TO_CHAR(v_calc_gpa, 'FM990.00');
        pr_log_action('GPA_UPDATE', p_student_id, NULL, v_details);
    END IF;
END pr_recalculate_gpa;
/

-- ============================================================================
-- Verification Blocks
-- ============================================================================

-- 1. Test pr_round_score (verifying 87.3 -> 87.5 as required by Task 2.2)
DECLARE
    v_test NUMBER := 87.3;
BEGIN
    pr_round_score(v_test);
    DBMS_OUTPUT.PUT_LINE('Test pr_round_score: 87.3 rounded is ' || v_test);
END;
/

-- 2. Test procedures inside a safe transaction with ROLLBACK
DECLARE
    v_msg     VARCHAR2(100);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    -- Test pr_enroll_student (eligible)
    pr_enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('pr_enroll_student (1010 in 103): ' || v_msg);

    -- Test pr_enroll_student (already enrolled)
    pr_enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('pr_enroll_student (1001 in 101): ' || v_msg);

    -- Test pr_record_score (valid)
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('pr_record_score (enrollment 3, score 91.2): ' || v_msg);

    -- Test pr_record_score (out of bounds)
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('pr_record_score (enrollment 5, score 105): ' || v_msg);

    -- Test pr_recalculate_gpa
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('pr_recalculate_gpa (1001): Old=' || v_old_gpa || ' New=' || v_new_gpa);

    -- Clean up test modifications
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Rollback completed: database unchanged.');
END;
/
