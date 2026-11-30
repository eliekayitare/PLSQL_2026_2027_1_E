-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg AS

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

    -- ========================================================================
    -- Private session state variables (Phase 3.4)
    -- ========================================================================
    g_enrolled        PLS_INTEGER := 0;
    g_rejected        PLS_INTEGER := 0;
    g_scores_saved    PLS_INTEGER := 0;
    g_scores_rejected PLS_INTEGER := 0;
    g_gpa_updates     PLS_INTEGER := 0;
    g_session_start   TIMESTAMP;
    g_current_sem     courses.semester%TYPE;

    -- ========================================================================
    -- Private routine: log_action
    -- Purpose : Inserts an audit row into REGISTRAR_LOG
    -- Params  : p_action (IN), p_student_id (IN), p_course_id (IN),
    --           p_details (IN)
    -- Rules   : R8, R9 (no COMMIT or ROLLBACK)
    -- ========================================================================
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
            details,
            logged_by,
            logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            SUBSTR(p_details, 1, 400),
            USER,
            SYSDATE
        );
    END log_action;

    -- ========================================================================
    -- Private routine: can_enroll
    -- Purpose : Checks enrollment eligibility in required priority order
    -- Params  : p_student_id (IN), p_course_id (IN) -> RETURN VARCHAR2
    -- Rules   : R1, R2, R3, R4 (via reg_constants_pkg and reg_util_pkg)
    -- ========================================================================
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_stu_status  students.status%TYPE;
        v_stu_gpa     students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_dup_count   NUMBER := 0;
        v_seats_left  NUMBER;
        v_course_num  NUMBER;
    BEGIN
        BEGIN
            SELECT status, NVL(gpa, 0)
              INTO v_stu_status, v_stu_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_stu_status IS NULL OR v_stu_status <> reg_constants_pkg.c_status_active THEN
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
          INTO v_dup_count
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id;

        IF v_dup_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats_left := reg_util_pkg.seats_left(p_course_id);
        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        BEGIN
            v_course_num := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
        EXCEPTION
            WHEN VALUE_ERROR THEN
                v_course_num := 0;
        END;

        IF v_course_num >= 500 AND v_stu_gpa < reg_constants_pkg.c_min_gpa_500_level THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ========================================================================
    -- Public routine: enroll_student (by course_id)
    -- Purpose : Validates and enrolls a student by course_id, logging result
    -- Params  : p_student_id (IN), p_course_id (IN), p_message (OUT)
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ========================================================================
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_status_msg  VARCHAR2(50);
        v_stu_name    VARCHAR2(120);
        v_course_code courses.course_code%TYPE;
        v_semester    courses.semester%TYPE;
    BEGIN
        v_status_msg := can_enroll(p_student_id, p_course_id);

        IF v_status_msg <> 'OK' THEN
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ' || v_status_msg;
            log_action(
                p_action     => reg_constants_pkg.c_log_enroll_rejected,
                p_student_id => p_student_id,
                p_course_id  => p_course_id,
                p_details    => p_message
            );
            RETURN;
        END IF;

        SELECT course_code, NVL(semester, g_current_sem)
          INTO v_course_code, v_semester
          FROM courses
         WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            student_id,
            course_id,
            status
        ) VALUES (
            p_student_id,
            p_course_id,
            reg_constants_pkg.c_status_active
        );

        v_stu_name := reg_util_pkg.student_name(p_student_id);
        g_enrolled := g_enrolled + 1;
        p_message  := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || v_semester || ')';

        log_action(
            p_action     => reg_constants_pkg.c_log_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    END enroll_student;

    -- ========================================================================
    -- Public routine: enroll_student (by course_code)
    -- Purpose : Looks up course_id by course_code and delegates to ID version
    -- Params  : p_student_id (IN), p_course_code (IN), p_message (OUT)
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ========================================================================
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
                g_rejected := g_rejected + 1;
                p_message  := 'Rejected: COURSE NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_log_enroll_rejected,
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

    -- ========================================================================
    -- Public routine: record_score
    -- Purpose : Validates score range, rounds to 0.5, sets grade, and logs
    -- Params  : p_enrollment_id (IN), p_score (IN), p_message (OUT)
    -- Rules   : R5, R6, R8, R9
    -- ========================================================================
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_old_grade  enrollments.grade%TYPE;
        v_new_score  enrollments.score%TYPE;
        v_new_grade  enrollments.grade%TYPE;
    BEGIN
        BEGIN
            SELECT student_id, course_id, score, grade
              INTO v_student_id, v_course_id, v_old_score, v_old_grade
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rejected := g_scores_rejected + 1;
                p_message         := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_log_score_rejected,
                    p_student_id => NULL,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (enrollment_id=' || p_enrollment_id || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rejected := g_scores_rejected + 1;
            p_message         := 'Rejected: INVALID SCORE';
            log_action(
                p_action     => reg_constants_pkg.c_log_score_rejected,
                p_student_id => v_student_id,
                p_course_id  => v_course_id,
                p_details    => p_message || ' (score=' || NVL(TO_CHAR(p_score), 'NULL') || ')'
            );
            RETURN;
        END IF;

        v_new_score := reg_util_pkg.round_score(p_score);
        v_new_grade := reg_util_pkg.letter_grade(v_new_score);

        UPDATE enrollments
           SET score = v_new_score,
               grade = v_new_grade
         WHERE enrollment_id = p_enrollment_id;

        g_scores_saved := g_scores_saved + 1;
        p_message      := 'Score saved: ' || TO_CHAR(v_new_score, 'FM990.0') || ' (' || v_new_grade || ')';

        log_action(
            p_action     => reg_constants_pkg.c_log_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Enrollment ' || p_enrollment_id ||
                            ': score ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || TO_CHAR(v_new_score) ||
                            ', grade ' || NVL(v_old_grade, 'NULL') || ' -> ' || v_new_grade
        );
    END record_score;

    -- ========================================================================
    -- Public routine: recalculate_gpa
    -- Purpose : Recalculates GPA when >= 1 graded score exists, capped at 4.00
    -- Params  : p_student_id (IN), p_old_gpa (OUT), p_new_gpa (OUT)
    -- Rules   : R7, R8, R9
    -- ========================================================================
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score    NUMBER;
        v_graded_count NUMBER;
        v_calc_gpa     NUMBER(3,2);
    BEGIN
        SELECT gpa
          INTO p_old_gpa
          FROM students
         WHERE student_id = p_student_id;

        SELECT COUNT(score), AVG(score)
          INTO v_graded_count, v_avg_score
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;

        IF v_graded_count = 0 OR v_avg_score IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_calc_gpa := LEAST(
            reg_constants_pkg.c_gpa_max,
            ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2)
        );
        p_new_gpa := v_calc_gpa;

        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        g_gpa_updates := g_gpa_updates + 1;

        log_action(
            p_action     => reg_constants_pkg.c_log_gpa_update,
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL') ||
                            ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
        );
    END recalculate_gpa;

    -- ========================================================================
    -- Public routine: print_session_summary
    -- Purpose : Prints session start time, semester, and session counters
    -- Params  : None
    -- Rules   : R9 (read-only)
    -- ========================================================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Current semester: ' || NVL(g_current_sem, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
    END print_session_summary;

    -- ========================================================================
    -- Public routine: reset_session
    -- Purpose : Resets all session counters to zero
    -- Params  : None
    -- Rules   : R9 (no DB writes)
    -- ========================================================================
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
          INTO g_current_sem
          FROM (
              SELECT semester
                FROM courses
               WHERE semester IS NOT NULL
               ORDER BY course_id DESC
          )
         WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_sem := 'Current';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_sem);
END registrar_pkg;
/

-- To Verify the Package Type and Status

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;


