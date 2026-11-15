-- ==========================================================
-- Purpose: Record registrar actions in REGISTRAR_LOG.
-- Parameters: p_action, p_student_id, p_course_id, p_details.
-- Rules: R8.
-- Names: Nelia Pius Okumu
-- ID   : 28215
-- ==========================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id, details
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

-- =============================================
-- Purpose: Round a score to the nearest 0.5.
-- Parameter: p_score IN OUT NUMBER.
-- Rule: R5.
-- Names: Nelia Pius Okumu
-- ID: 28215
-- =============================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- Testing
SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/

-- ============================================================
-- Purpose: Enroll a student after checking registration rules.
-- Parameters: p_student_id IN, p_course_id IN, p_message OUT.
-- Rules: R1, R2, R3, R4, R8.
-- Names: Nelia Pius Okumu
-- ID: 28215
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result      VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active'
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in course ' || v_course_code
        );

        p_message := 'Enrolled: ' ||
                     fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;

    ELSE
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;
    END IF;
END pr_enroll_student;
/

-- =========================================================
-- Purpose: Validate, round and save a student's score.
-- Parameters: p_enrollment_id IN, p_score IN, p_message OUT.
-- Rules: R5, R6, R8.
-- Nmaes: Nelia Pius Okumu
-- ID: 28215
-- =========================================================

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
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: enrollment not found';
            RETURN;
    END;

    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: score must be between 0 and 100';

    ELSE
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
                'Enrollment not found during update'
            );

            p_message := 'Rejected: enrollment not found';

        ELSE
            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || v_new_score ||
                ', Grade: ' || v_grade
            );

            p_message := 'Score saved: ' ||
                         v_new_score || ' (' || v_grade || ')';
        END IF;
    END IF;
END pr_record_score;
/

-- ==========================================================
-- Purpose: Recalculate and update a student's GPA.
-- Parameters: p_student_id IN, p_old_gpa OUT, p_new_gpa OUT.
-- Rules: R7, R8.
-- Names: Nelia Pius Okumu
-- ID: 28215
-- ==========================================================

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

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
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
            ', New GPA: ' || p_new_gpa
        );
    END IF;
END pr_recalculate_gpa;
/

-- Testing the procedures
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