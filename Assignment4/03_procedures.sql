
-- =========================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- Phase 2: Core Procedures
-- =========================================================


-- =========================================================
-- PROCEDURE: PR_LOG_ACTION
-- Purpose: Records an action in REGISTRAR_LOG.
-- Parameters:
--   p_action IN registrar_log.action%TYPE
--   p_student_id IN registrar_log.student_id%TYPE
--   p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL
--   p_details IN registrar_log.details%TYPE DEFAULT NULL
-- Returns: No return value.
-- Business Rule: R8 (All required actions must be logged).
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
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
END;
/


-- =========================================================
-- PROCEDURE: PR_ROUND_SCORE
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameters:
--   p_score IN OUT NUMBER - Score before and after rounding.
-- Returns: No return value.
-- Business Rule: R5 (Scores are rounded to the nearest 0.5).
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/


-- =========================================================
-- PROCEDURE: PR_ENROLL_STUDENT
-- Purpose: Enrolls a student when all enrollment rules are satisfied.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_course_id IN courses.course_id%TYPE
--   p_message OUT VARCHAR2 - Enrollment result message.
-- Returns: No return value.
-- Business Rules:
--   R1 - Only Active students may enroll.
--   R2 - No duplicate enrollment.
--   R3 - Course capacity must not be exceeded.
--   R4 - 500-level courses require GPA >= 3.0.
--   R8 - Enrollment and rejected enrollment actions are logged.
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result      VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            score,
            grade,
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

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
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
END;
/



-- =========================================================
-- PROCEDURE: PR_RECORD_SCORE
-- Purpose: Validates, rounds, and records an enrollment score.
-- Parameters:
--   p_enrollment_id IN enrollments.enrollment_id%TYPE
--   p_score IN NUMBER - Score to record.
--   p_message OUT VARCHAR2 - Score recording result.
-- Returns: No return value.
-- Business Rules:
--   R5 - Score must be 0-100 and rounded to nearest 0.5.
--   R6 - Grade is assigned according to the score.
--   R8 - Score changes and rejected scores are logged.
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_new_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    -- Check whether the enrollment exists.
    SELECT score, student_id, course_id
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- Reject scores outside the permitted range.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Rejected score: ' || NVL(TO_CHAR(p_score), 'NULL') ||
            '. Score must be between 0 and 100.'
        );

        p_message := 'Rejected: score must be between 0 and 100';

    ELSE

        v_new_score := p_score;

        -- Round the score using the required procedure.
        pr_round_score(v_new_score);

        -- Assign the grade using the required function.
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
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: enrollment not found';

        ELSE

            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || TO_CHAR(v_new_score)
            );

            p_message := 'Score saved: ' ||
                         TO_CHAR(v_new_score) ||
                         ' (' || v_grade || ')';

        END IF;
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

-- =========================================================
-- PROCEDURE: PR_RECALCULATE_GPA
-- Purpose: Recalculates and updates a student's GPA.
-- Parameters:
--   p_student_id IN students.student_id%TYPE
--   p_old_gpa OUT students.gpa%TYPE
--   p_new_gpa OUT students.gpa%TYPE
-- Returns: No return value.
-- Business Rule: R7 (GPA is calculated from graded scores).
--                R8 (GPA changes are logged).
-- =========================================================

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

    -- Start with the current GPA.
    p_new_gpa := p_old_gpa;

    -- Calculate the average of the student's graded scores.
    v_average := fn_student_average(p_student_id);

    -- If there are no graded courses, leave the GPA unchanged.
    IF v_average IS NULL THEN
        RETURN;
    END IF;

    -- Apply GPA rule R7.
    p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4.00);

    -- Update and log only when the GPA has changed.
    IF p_new_gpa <> p_old_gpa THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || TO_CHAR(p_old_gpa) ||
            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

    END IF;
END;
/


-- =========================================================
-- REQUIRED TEST FOR PROCEDURE 2.2
-- Expected: 87.3 becomes 87.5
-- =========================================================

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/
