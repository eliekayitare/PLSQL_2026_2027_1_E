-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4: The AUCA Registrar Module
-- Phase 2: Core Procedures
-- Student: Jarwin Monboe (26233)
-- Branch: 26233_jarwin_monboe_assignment4
-- =====================================================================


-- =====================================================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG; used by every other procedure
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Returns : none (procedure)
-- Rules   : R8, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id,
        details, logged_by, logged_at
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
END pr_log_action;
/


-- =====================================================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER (rounded value is handed back here)
-- Returns : none (procedure)
-- Rules   : R5, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/


-- =====================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls an eligible student in a course, or logs the rejection
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Returns : none (procedure); result text is returned through p_message
-- Rules   : R1, R2, R3, R4 (via fn_can_enroll), R8, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_eligibility VARCHAR2(100);
    v_student_name VARCHAR2(200);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_eligibility := fn_can_enroll(p_student_id, p_course_id);

    IF v_eligibility = 'OK' THEN

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        v_student_name := fn_student_name(p_student_id);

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
            v_eligibility
        );

        p_message := 'Rejected: ' || v_eligibility;

    END IF;
END pr_enroll_student;
/


-- =====================================================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and records a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  NUMBER
--           p_message       OUT VARCHAR2
-- Returns : none (procedure); result text is returned through p_message
-- Rules   : R5, R6, R8, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    SELECT MAX(student_id),
           MAX(course_id),
           MAX(score)
    INTO v_student_id,
         v_course_id,
         v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- Rule R5: Score must be between 0 and 100.
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
        );

        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;
    END IF;

    -- Round score using the required procedure.
    pr_round_score(v_score);

    -- Convert score into a letter grade.
    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    -- Detect a missing enrollment using SQL%ROWCOUNT.
    IF SQL%ROWCOUNT = 0 THEN

        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: Enrollment not found';

    ELSE

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_score) ||
            ', Grade: ' || v_grade
        );

        p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                     ' (' || v_grade || ')';

    END IF;
END pr_record_score;
/


-- =====================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from graded scores
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Returns : none (procedure); old and new GPA returned through OUT params
-- Rules   : R7, R8, R9
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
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

    -- Only recalculate when at least one course is graded.
    IF v_average IS NOT NULL THEN

        p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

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
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/


-- =====================================================================
-- TEST: PR_ROUND_SCORE
-- Expected result: 87.5
-- =====================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);
    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/