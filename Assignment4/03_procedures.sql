
-- ===========================================
-- AUCA REGISTRAR MODULE
-- PHASE 2: CORE PROCEDURES
-- Author: Mazimpaka Ikirezi Ora Lesly
-- Student ID: 27802
-- ===========================================


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Records actions in REGISTRAR_LOG
-- Params  : p_action IN
--           p_student_id IN
--           p_course_id IN DEFAULT NULL
--           p_details IN DEFAULT NULL
-- Rules   : R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log(
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    VALUES(
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/


-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student in a course
-- Params  : p_student_id IN
--           p_course_id IN
--           p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_check VARCHAR2(50);
    v_name VARCHAR2(200);
    v_code courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN

        SELECT course_code
        INTO v_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments(
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score,
            grade
        )
        VALUES(
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active',
            NULL,
            NULL
        );

        v_name := fn_student_name(p_student_id);

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in ' || v_code
        );

        p_message := 'Enrolled: ' || v_name || ' in ' || v_code;

    ELSE

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_check
        );

        p_message := 'Rejected: ' || v_check;

    END IF;

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            'ALREADY ENROLLED'
        );
        p_message := 'Rejected: ALREADY ENROLLED';

    WHEN OTHERS THEN
        p_message := 'Enrollment error: ' || SQLERRM;
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records and grades an enrollment score
-- Params  : p_enrollment_id IN
--           p_score IN NUMBER
--           p_message OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_old_score enrollments.score%TYPE;
    v_new_score NUMBER;
    v_grade enrollments.grade%TYPE;
BEGIN
    SELECT student_id, course_id, score
    INTO v_student_id, v_course_id, v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    v_new_score := p_score;

    pr_round_score(v_new_score);

    v_grade := fn_letter_grade(v_new_score);

    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment not found'
        );

        p_message := 'Rejected: enrollment not found';
    ELSE

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || v_new_score
        );

        p_message := 'Score saved: ' || v_new_score ||
                     ' (' || v_grade || ')';
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: enrollment not found';
END;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA
-- Params  : p_student_id IN
--           p_old_gpa OUT
--           p_new_gpa OUT
-- Rules   : R7, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_new_gpa := p_old_gpa;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NOT NULL THEN

        p_new_gpa := LEAST(
            ROUND(v_average / 25, 2),
            4.00
        );

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            pr_log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || p_old_gpa ||
                ', New GPA: ' || p_new_gpa
            );
        END IF;
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/


-- ===========================================
-- TEST pr_round_score
-- ===========================================

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/


-- ===========================================
-- VERIFY PROCEDURES
-- ===========================================

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA'
)
ORDER BY object_name;


-- ===========================================
-- END OF PHASE 2
-- ===========================================
