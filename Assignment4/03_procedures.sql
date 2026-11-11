SET SERVEROUTPUT ON;

-- ============================================================
-- PROCEDURE 1: pr_log_action
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE DEFAULT NULL,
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
    )
    VALUES (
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


-- ============================================================
-- PROCEDURE 2: pr_round_score
-- ============================================================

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


-- ============================================================
-- PROCEDURE 3: pr_enroll_student
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_reason     VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_reason := fn_can_enroll(p_student_id, p_course_id);

    IF v_reason = 'OK' THEN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in course ' || v_course_code
        );

        p_message := 'Enrolled: student ' || p_student_id ||
                     ' in course ' || v_course_code;

    ELSE

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            'Enrollment rejected: ' || v_reason
        );

        p_message := 'Rejected: ' || v_reason;

    END IF;

EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Enrollment error: ' || SQLERRM;

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            'Unexpected enrollment error: ' || SQLERRM
        );
END;
/


-- ============================================================
-- PROCEDURE 4: pr_record_score
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  NUMBER;
    v_grade      enrollments.grade%TYPE;
BEGIN

    BEGIN
        SELECT student_id, course_id, score
        INTO v_student_id, v_course_id, v_old_score
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment ' || p_enrollment_id ||
                ' not found. Score request rejected.'
            );

            p_message := 'Rejected: enrollment not found.';
            RETURN;
    END;


    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL') ||
            '. Existing score unchanged.'
        );

        p_message := 'Rejected: score must be between 0 and 100.';
        RETURN;

    END IF;


    v_new_score := p_score;

    pr_round_score(v_new_score);

    v_grade := fn_letter_grade(v_new_score);


    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;


    IF SQL%ROWCOUNT = 1 THEN

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id ||
            ': old score ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', new score ' || TO_CHAR(v_new_score) ||
            ', grade ' || v_grade
        );

        p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                     ' (' || v_grade || ')';

    ELSE

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Score update failed for enrollment ' || p_enrollment_id
        );

        p_message := 'Rejected: score could not be updated.';

    END IF;

END;
/


-- ============================================================
-- PROCEDURE 5: pr_recalculate_gpa
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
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

    IF v_average IS NULL THEN
        RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);


    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/


-- ============================================================
-- VERIFY PROCEDURE COMPILATION
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT PROCEDURE COMPILATION STATUS
PROMPT ============================================

SELECT object_name, object_type, status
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


PROMPT
PROMPT ============================================
PROMPT PROCEDURE COMPILATION ERRORS
PROMPT ============================================

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA'
)
ORDER BY name, sequence;


-- ============================================================
-- TESTS FOR ALL FIVE PROCEDURES
-- ============================================================

SAVEPOINT phase2_test_start;

DECLARE
    v_message VARCHAR2(200);
    v_score NUMBER;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

BEGIN

    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('TESTING PHASE 2 PROCEDURES');
    DBMS_OUTPUT.PUT_LINE('============================================');


    pr_log_action(
        'ENROLL',
        1001,
        101,
        'Test of logging procedure'
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: Log action executed.');


    v_score := 87.3;

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE(
        'TEST 2: Rounded score 87.3 = ' || v_score
    );


    pr_enroll_student(1010, 103, v_message);

    DBMS_OUTPUT.PUT_LINE(
        'TEST 3: Enrollment 1010/103: ' || v_message
    );


    pr_record_score(3, 91.2, v_message);

    DBMS_OUTPUT.PUT_LINE(
        'TEST 4: Score for enrollment 3: ' || v_message
    );


    pr_record_score(5, 105, v_message);

    DBMS_OUTPUT.PUT_LINE(
        'TEST 5: Invalid score: ' || v_message
    );


    pr_record_score(9999, 80, v_message);

    DBMS_OUTPUT.PUT_LINE(
        'TEST 6: Missing enrollment: ' || v_message
    );


    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'TEST 7: Student 1001 GPA: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'TEST 8: Student 1010 GPA: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 2 TESTS COMPLETED');
    DBMS_OUTPUT.PUT_LINE('============================================');

END;
/


ROLLBACK TO phase2_test_start;


-- ============================================================
-- FINAL VERIFICATION AFTER TEST ROLLBACK
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT FINAL PROCEDURE STATUS
PROMPT ============================================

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


