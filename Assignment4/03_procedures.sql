SET SERVEROUTPUT ON;


-- =========================================================
-- PROCEDURE 1: pr_log_action
-- Purpose : Inserts an activity record into REGISTRAR_LOG.
-- Params  : p_action     IN REGISTRAR_LOG.ACTION%TYPE
--           p_student_id IN REGISTRAR_LOG.STUDENT_ID%TYPE
--           p_course_id  IN REGISTRAR_LOG.COURSE_ID%TYPE
--                        DEFAULT NULL
--           p_details    IN REGISTRAR_LOG.DETAILS%TYPE
--                        DEFAULT NULL
-- Returns : None
-- Rules   : R8
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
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

END;
/


-- =========================================================
-- PROCEDURE 2: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5.
-- Params  : p_score IN OUT NUMBER
-- Returns : The rounded score through p_score.
-- Rules   : R5
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN

    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;

END;
/


-- =========================================================
-- PROCEDURE 3: pr_enroll_student
-- Purpose : Enrolls an eligible student in a course.
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
--           p_course_id  IN COURSES.COURSE_ID%TYPE
--           p_message    OUT VARCHAR2
-- Returns : Enrollment result through p_message.
-- Rules   : R1, R2, R3, R4, R8
-- Uses    : fn_can_enroll, fn_student_name, pr_log_action
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_check_result VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code  courses.course_code%TYPE;

BEGIN
    v_check_result := fn_can_enroll(
        p_student_id,
        p_course_id
    );

    IF v_check_result <> 'OK' THEN

        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => v_check_result
        );

        p_message := 'Rejected: ' || v_check_result;

        RETURN;
    END IF;

    v_student_name := fn_student_name(p_student_id);

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;


    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id,
        enrollment_date,
        status,
        score,
        grade
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        p_student_id,
        p_course_id,
        SYSDATE,
        'Active',
        NULL,
        NULL
    );

    pr_log_action(
        p_action     => 'ENROLL',
        p_student_id => p_student_id,
        p_course_id  => p_course_id,
        p_details    => 'Enrollment successful'
    );

    p_message := 'Enrolled: ' ||
                 v_student_name ||
                 ' in ' ||
                 v_course_code;

EXCEPTION

    WHEN DUP_VAL_ON_INDEX THEN

        pr_log_action(
            p_action     => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'ALREADY ENROLLED'
        );

        p_message := 'Rejected: ALREADY ENROLLED';

END;
/


-- =========================================================
-- PROCEDURE 4: pr_record_score
-- Purpose : Validates, rounds and saves a student's score
--           and corresponding letter grade.
-- Params  : p_enrollment_id IN ENROLLMENTS.ENROLLMENT_ID%TYPE
--           p_score         IN NUMBER
--           p_message       OUT VARCHAR2
-- Returns : Result message through p_message.
-- Rules   : R5, R6, R8
-- Uses    : pr_round_score, fn_letter_grade, pr_log_action
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score enrollments.score%TYPE;
    v_old_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_found BOOLEAN := TRUE;

BEGIN
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_student_id := NULL;
                v_course_id := NULL;
        END;

        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Invalid score: ' ||
                            NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: score must be between 0 and 100';

        RETURN;
    END IF;

    BEGIN
        SELECT
            score,
            student_id,
            course_id
        INTO
            v_old_score,
            v_student_id,
            v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_found := FALSE;
    END;

    v_score := p_score;

    pr_round_score(v_score);

    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET
        score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 OR NOT v_found THEN

        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Enrollment ID not found: ' ||
                            TO_CHAR(p_enrollment_id)
        );

        p_message := 'Rejected: enrollment not found';

        RETURN;
    END IF;

    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'Old score: ' ||
                        NVL(TO_CHAR(v_old_score), 'NULL') ||
                        ', New score: ' ||
                        TO_CHAR(v_score)
    );

    p_message := 'Score saved: ' ||
                 TO_CHAR(v_score) ||
                 ' (' || v_grade || ')';

END;
/


-- =========================================================
-- PROCEDURE 5: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA using graded scores.
-- Params  : p_student_id IN STUDENTS.STUDENT_ID%TYPE
--           p_old_gpa    OUT STUDENTS.GPA%TYPE
--           p_new_gpa    OUT STUDENTS.GPA%TYPE
-- Returns : Old and new GPA through OUT parameters.
-- Rules   : R7, R8
-- Uses    : fn_student_average, pr_log_action
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN] | ID: [29684]
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
    v_current_gpa students.gpa%TYPE;

BEGIN
    SELECT gpa
    INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;
    p_new_gpa := v_current_gpa;

    v_average := fn_student_average(p_student_id);


    IF v_average IS NULL THEN
        RETURN;
    END IF;
    
    p_new_gpa := LEAST(
        4.00,
        ROUND(v_average / 25, 2)
    );

    IF p_old_gpa IS NULL
       OR p_old_gpa <> p_new_gpa THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'Old GPA: ' ||
                            NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                            ', New GPA: ' ||
                            TO_CHAR(p_new_gpa)
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;

END;
/


DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Original score: ' || v_score
    );

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score: ' || v_score
    );
END;
/


