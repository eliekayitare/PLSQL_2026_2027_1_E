
-- =========================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- Phase 2: Core Procedures
-- =========================================================


-- =========================================================
-- PROCEDURE 2.1: PR_LOG_ACTION
-- Purpose : Inserts an action into REGISTRAR_LOG.
-- Params  :
--   p_action     IN - Action being recorded
--   p_student_id IN - Student involved
--   p_course_id  IN - Course involved, optional
--   p_details    IN - Additional details, optional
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
-- PROCEDURE 2.2: PR_ROUND_SCORE
-- Purpose : Rounds a score to the nearest 0.5.
-- Params  :
--   p_score IN OUT NUMBER - Score received and returned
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
-- PROCEDURE 2.3: PR_ENROLL_STUDENT
-- Purpose : Enrolls a student if all enrollment rules pass.
-- Params  :
--   p_student_id IN  - Student to enroll
--   p_course_id  IN  - Course to enroll in
--   p_message    OUT - Enrollment result message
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
-- PROCEDURE 2.4: PR_RECORD_SCORE
-- Purpose : Records a valid score and its letter grade.
-- Params  :
--   p_enrollment_id IN  - Enrollment receiving the score
--   p_score         IN  - Score to record
--   p_message       OUT - Result message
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
    -- Get the existing score and enrollment details.
    -- The aggregate query returns one row even when the ID is missing.
    SELECT
        MAX(score),
        MAX(student_id),
        MAX(course_id)
    INTO
        v_old_score,
        v_student_id,
        v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- Reject scores outside the permitted range.
    IF p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Rejected score: ' || p_score ||
            '. Score must be between 0 and 100.'
        );

        p_message := 'Rejected: score must be between 0 and 100';

    ELSE

        v_new_score := p_score;

        -- Round the score using the required procedure.
        pr_round_score(v_new_score);

        -- Get the letter grade using the required function.
        v_grade := fn_letter_grade(v_new_score);

        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        -- Check whether the enrollment ID existed.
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
END;
/


-- =========================================================
-- PROCEDURE 2.5: PR_RECALCULATE_GPA
-- Purpose : Recalculates a student's GPA using graded scores.
-- Params  :
--   p_student_id IN  - Student whose GPA is recalculated
--   p_old_gpa    OUT - GPA before recalculation
--   p_new_gpa    OUT - GPA after recalculation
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
