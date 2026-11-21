-- ============================================================================
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, score recording, GPA recalculation, session state &
--          audit logging (R1-R9)
-- Public : enroll_student (2 versions), record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================

-- ==================== 3.1. The specification ====================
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

    -- ==================== 3.4. Session state ====================
    g_start_time          TIMESTAMP;
    g_current_semester    VARCHAR2(50);
    g_enrolled_cnt        PLS_INTEGER := 0;
    g_rejected_cnt        PLS_INTEGER := 0;
    g_scores_saved_cnt    PLS_INTEGER := 0;
    g_scores_rejected_cnt PLS_INTEGER := 0;
    g_gpa_updates_cnt     PLS_INTEGER := 0;

    -- Forward declarations for private routines in 3.2
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2;

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    );

    -- ==================== 3.2. Private routines ====================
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

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_stu_status   students.status%TYPE;
        v_stu_gpa      students.gpa%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_seats_left   NUMBER;
        v_dup_cnt      NUMBER;
        v_code_digits  VARCHAR2(20);
        v_course_level NUMBER;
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

        IF NVL(v_stu_status, '') <> reg_constants_pkg.c_status_active THEN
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
          AND course_id = p_course_id;

        IF v_dup_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats_left := reg_util_pkg.seats_left(p_course_id);
        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        v_code_digits := REGEXP_SUBSTR(v_course_code, '[0-9]+');
        IF v_code_digits IS NOT NULL THEN
            v_course_level := TO_NUMBER(v_code_digits);
            IF v_course_level >= reg_constants_pkg.c_level_500_min
               AND NVL(v_stu_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ==================== 3.3. Public procedures ====================
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(50);
        v_stu_name    VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
        v_next_id     NUMBER;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);
        v_stu_name := reg_util_pkg.student_name(p_student_id);

        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_code := TO_CHAR(p_course_id);
        END;

        IF v_check = 'OK' THEN
            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO v_next_id
            FROM enrollments;

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            ) VALUES (
                v_next_id,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_status_active
            );

            g_enrolled_cnt := g_enrolled_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Enrolled ' || v_stu_name || ' in ' || v_course_code || ' (' || g_current_semester || ')'
            );
            p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';
        ELSE
            g_rejected_cnt := g_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                'Rejected: ' || v_check
            );
            p_message := 'Rejected: ' || v_check;
        END IF;
    END enroll_student;

    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                NULL,
                'Rejected: COURSE NOT FOUND (' || p_course_code || ')'
            );
            p_message := 'Rejected: COURSE NOT FOUND';
    END enroll_student;

    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_old_score  enrollments.score%TYPE;
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(5);
    BEGIN
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
            BEGIN
                SELECT student_id, course_id
                INTO v_student_id, v_course_id
                FROM enrollments
                WHERE enrollment_id = p_enrollment_id;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    v_student_id,
                    v_course_id,
                    'Invalid score ' || NVL(TO_CHAR(p_score), 'NULL') || ' for enrollment ' || p_enrollment_id
                );
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    log_action(
                        reg_constants_pkg.c_log_score_rejected,
                        NULL,
                        NULL,
                        'Invalid score ' || NVL(TO_CHAR(p_score), 'NULL') || ' for missing enrollment ' || p_enrollment_id
                    );
            END;
            p_message := 'Rejected, score unchanged';
            RETURN;
        END IF;

        SELECT score, student_id, course_id
        INTO v_old_score, v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ' score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || v_rounded || ' (' || v_grade || ')'
        );
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );
            p_message := 'Rejected, score unchanged';
    END record_score;

    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score NUMBER;
        v_calc_gpa  NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_avg_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_avg_score IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_calc_gpa := LEAST(
            reg_constants_pkg.c_max_gpa,
            ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2)
        );

        p_new_gpa := v_calc_gpa;

        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            g_gpa_updates_cnt := g_gpa_updates_cnt + 1;
            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA updated: ' || NVL(TO_CHAR(p_old_gpa, '0.00'), 'NULL') || ' -> ' || TO_CHAR(p_new_gpa, '0.00')
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- ==================== 3.4. Session state & initialization ====================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== REGISTRAR SESSION SUMMARY ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || NVL(g_current_semester, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled_cnt || ', Rejected ' || g_rejected_cnt || ', Scores saved ' || g_scores_saved_cnt || ', Scores rejected ' || g_scores_rejected_cnt || ', GPA updates ' || g_gpa_updates_cnt);
    END print_session_summary;

    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt        := 0;
        g_rejected_cnt        := 0;
        g_scores_saved_cnt    := 0;
        g_scores_rejected_cnt := 0;
        g_gpa_updates_cnt     := 0;
    END reset_session;

BEGIN
    g_start_time := SYSTIMESTAMP;

    BEGIN
        SELECT semester
        INTO g_current_semester
        FROM (
            SELECT semester
            FROM courses
            WHERE semester IS NOT NULL
            ORDER BY course_id DESC
        )
        WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            g_current_semester := 'Current';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/

SET SERVEROUTPUT ON;
BEGIN
    registrar_pkg.print_session_summary;
END;
/