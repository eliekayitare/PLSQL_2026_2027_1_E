-- ============================================================================
-- File: 04_registrar_pkg.sql
-- Phase 3: registrar_pkg (private routines, state, initialization)
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

CREATE OR REPLACE PACKAGE registrar_pkg AS
/*
PACKAGE: registrar_pkg
Purpose: Core academic registration, score recording, GPA recalculation, and
         session state/audit tracking
Public:  enroll_student (by course_id and by course_code), record_score,
         recalculate_gpa, print_session_summary, reset_session
Private: can_enroll, log_action, package session state & initialization
Author:  Daddy Muhire | ID: 29637
*/

    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Package session state variables
    g_session_start     TIMESTAMP   := SYSTIMESTAMP;
    g_current_semester  VARCHAR2(30);
    g_enrolled_cnt      PLS_INTEGER := 0;
    g_rejected_cnt      PLS_INTEGER := 0;
    g_scores_saved_cnt  PLS_INTEGER := 0;
    g_scores_rej_cnt    PLS_INTEGER := 0;
    g_gpa_updated_cnt   PLS_INTEGER := 0;

    /*
    FUNCTION: can_enroll (private helper)
    Parameters: p_student_id IN NUMBER, p_course_id IN NUMBER
    Rules: R1-R4, R7 (student exists & Active, course exists, no duplicate
           enrollment, seats available, 500+ level requires GPA >= 3.0)
    */
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_stu_status  students.status%TYPE;
        v_stu_gpa     students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_seats_left  NUMBER;
        v_dup_cnt     NUMBER;
        v_num_prefix  NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
              INTO v_stu_status, v_stu_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_stu_status IS NULL OR UPPER(TRIM(v_stu_status)) <> UPPER(reg_constants_pkg.c_status_active) THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
          INTO v_dup_cnt
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id;

        IF v_dup_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats_left := reg_util_pkg.seats_left(p_course_id);
        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        BEGIN
            v_num_prefix := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
        EXCEPTION
            WHEN VALUE_ERROR THEN
                v_num_prefix := 0;
        END;

        IF v_num_prefix >= 500 AND NVL(v_stu_gpa, 0) < reg_constants_pkg.c_min_500_gpa THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    /*
    PROCEDURE: log_action (private helper)
    Parameters: p_action, p_student_id, p_course_id, p_details
    Rules: R8 (inserts audit row into REGISTRAR_LOG using REGISTRAR_LOG_SEQ)
    */
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            SUBSTR(p_details, 1, 400)
        );
    END log_action;

    /*
    PROCEDURE: enroll_student (overload 1: by course_id)
    Parameters: p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    Rules: R1-R4, R7, R8
    */
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_stu_name    VARCHAR2(200);
        v_next_id     NUMBER;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check <> 'OK' THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_check;
            log_action(
                p_action     => reg_constants_pkg.c_act_enroll_rej,
                p_student_id => p_student_id,
                p_course_id  => p_course_id,
                p_details    => p_message
            );
            RETURN;
        END IF;

        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;

        SELECT NVL(MAX(enrollment_id), 0) + 1
          INTO v_next_id
          FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            score,
            grade
        ) VALUES (
            v_next_id,
            p_student_id,
            p_course_id,
            SYSDATE,
            reg_constants_pkg.c_status_active,
            NULL,
            NULL
        );

        v_stu_name := reg_util_pkg.student_name(p_student_id);
        g_enrolled_cnt := g_enrolled_cnt + 1;
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    END enroll_student;

    /*
    PROCEDURE: enroll_student (overload 2: by course_code)
    Parameters: p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    Rules: R1-R4, R7, R8 (resolves course_code and delegates to enroll_student(NUMBER))
    */
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
              INTO v_course_id
              FROM courses
             WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_rejected_cnt := g_rejected_cnt + 1;
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_act_enroll_rej,
                    p_student_id => p_student_id,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (' || p_course_code || ')'
                );
                RETURN;
        END;

        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
    END enroll_student;

    /*
    PROCEDURE: record_score
    Parameters: p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    Rules: R5, R6, R8 (validates score range 0..100, rounds to 0.5, sets grade, logs)
    */
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(5);
    BEGIN
        BEGIN
            SELECT student_id, course_id
              INTO v_student_id, v_course_id
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rej_cnt := g_scores_rej_cnt + 1;
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_act_score_rej,
                    p_student_id => NULL,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (ID ' || p_enrollment_id || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: SCORE OUT OF RANGE';
            log_action(
                p_action     => reg_constants_pkg.c_act_score_rej,
                p_student_id => v_student_id,
                p_course_id  => v_course_id,
                p_details    => p_message || ' (' || NVL(TO_CHAR(p_score), 'NULL') || ')'
            );
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
           SET score = v_rounded,
               grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => p_message
        );
    END record_score;

    /*
    PROCEDURE: recalculate_gpa
    Parameters: p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    Rules: R4, R8 (GPA = LEAST(ROUND(AVG(score) / 25, 2), 4), updates STUDENTS, logs)
    */
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score  NUMBER;
        v_graded_cnt NUMBER;
        v_raw_gpa    NUMBER;
    BEGIN
        SELECT NVL(gpa, 0)
          INTO p_old_gpa
          FROM students
         WHERE student_id = p_student_id;

        SELECT COUNT(score), AVG(score)
          INTO v_graded_cnt, v_avg_score
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;

        IF v_graded_cnt = 0 THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_raw_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
        p_new_gpa := LEAST(v_raw_gpa, reg_constants_pkg.c_max_gpa);

        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        g_gpa_updated_cnt := g_gpa_updated_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_act_gpa_upd,
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA updated: ' || TO_CHAR(p_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
        );
    END recalculate_gpa;

    /*
    PROCEDURE: print_session_summary
    Rules: R9 (prints session start, semester, and action counters)
    */
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || NVL(g_current_semester, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled_cnt
            || ', Rejected ' || g_rejected_cnt
            || ', Scores saved ' || g_scores_saved_cnt
            || ', Scores rejected ' || g_scores_rej_cnt
            || ', GPA updates ' || g_gpa_updated_cnt);
    END print_session_summary;

    /*
    PROCEDURE: reset_session
    Rules: R9 (resets session counters to zero)
    */
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updated_cnt  := 0;
    END reset_session;

BEGIN
    -- Package initialization block (runs once when package state is first instantiated)
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
          INTO g_current_semester
          FROM courses
         WHERE semester IS NOT NULL
           AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Current Term';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/