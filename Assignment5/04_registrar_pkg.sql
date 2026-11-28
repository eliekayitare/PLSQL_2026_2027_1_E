-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Isano Manyovu Prince Julien | ID: 29762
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
    g_enrolled_cnt     PLS_INTEGER := 0;
    g_rejected_cnt     PLS_INTEGER := 0;
    g_scores_saved_cnt PLS_INTEGER := 0;
    g_scores_rej_cnt   PLS_INTEGER := 0;
    g_gpa_updates_cnt  PLS_INTEGER := 0;
    g_session_start    TIMESTAMP;
    g_current_semester VARCHAR2(100);

    -- -------------------------------------------
    -- Routine : can_enroll
    -- Purpose : Validates enrollment eligibility rules in strict order
    -- Params  : p_student_id (IN NUMBER), p_course_id (IN NUMBER)
    -- Rules   : R1, R2, R3, R4, c_status_active, c_min_gpa_500, reg_util_pkg.seats_left
    -- -------------------------------------------
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_seats_left  NUMBER;
        v_dup_cnt     NUMBER := 0;
    BEGIN
        BEGIN
            SELECT status, NVL(gpa, 0)
              INTO v_status, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_status_active THEN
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

        IF SUBSTR(UPPER(TRIM(v_course_code)), 3, 1) = '5'
           AND v_gpa < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- -------------------------------------------
    -- Routine : log_action
    -- Purpose : Writes one audit row into REGISTRAR_LOG
    -- Params  : p_action (IN VARCHAR2), p_student_id (IN NUMBER),
    --           p_course_id (IN NUMBER), p_details (IN VARCHAR2)
    -- Rules   : R8, R9
    -- -------------------------------------------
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

    -- -------------------------------------------
    -- Routine : enroll_student
    -- Purpose : Enrolls student by course_id if eligible, else logs rejection
    -- Params  : p_student_id (IN NUMBER), p_course_id (IN NUMBER),
    --           p_message (OUT VARCHAR2)
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- -------------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(30);
        v_course_code courses.course_code%TYPE;
        v_stu_name    VARCHAR2(200);
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check <> 'OK' THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_check;
            log_action(
                p_action     => reg_constants_pkg.c_act_enroll_rejected,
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
        g_enrolled_cnt := g_enrolled_cnt + 1;
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code
                     || ' (' || g_current_semester || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    END enroll_student;

    -- -------------------------------------------
    -- Routine : enroll_student
    -- Purpose : Resolves course_code to course_id and delegates to ID overload
    -- Params  : p_student_id (IN NUMBER), p_course_code (IN VARCHAR2),
    --           p_message (OUT VARCHAR2)
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- -------------------------------------------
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
                    p_action     => reg_constants_pkg.c_act_enroll_rejected,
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

    -- -------------------------------------------
    -- Routine : record_score
    -- Purpose : Validates, rounds, and records score and letter grade
    -- Params  : p_enrollment_id (IN NUMBER), p_score (IN NUMBER),
    --           p_message (OUT VARCHAR2)
    -- Rules   : R5, R6, R8, R9
    -- -------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id    enrollments.student_id%TYPE;
        v_course_id     enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_grade         VARCHAR2(2);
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
                    p_action     => reg_constants_pkg.c_act_score_rejected,
                    p_student_id => NULL,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (enrollment_id=' || NVL(TO_CHAR(p_enrollment_id), 'NULL') || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: INVALID SCORE';
            log_action(
                p_action     => reg_constants_pkg.c_act_score_rejected,
                p_student_id => v_student_id,
                p_course_id  => v_course_id,
                p_details    => p_message || ' (score=' || NVL(TO_CHAR(p_score), 'NULL') || ')'
            );
            RETURN;
        END IF;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade         := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
           SET score = v_rounded_score
         WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded_score, 'FM990.0')
                     || ' (' || v_grade || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => p_message || ' (enrollment_id=' || p_enrollment_id || ')'
        );
    END record_score;

    -- -------------------------------------------
    -- Routine : recalculate_gpa
    -- Purpose : Recalculates and updates student GPA from graded enrollments
    -- Params  : p_student_id (IN NUMBER), p_old_gpa (OUT NUMBER),
    --           p_new_gpa (OUT NUMBER)
    -- Rules   : R7, R8, R9
    -- -------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score  NUMBER;
        v_graded_cnt NUMBER := 0;
        v_calc_gpa   NUMBER;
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

        v_calc_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
        IF v_calc_gpa > reg_constants_pkg.c_max_gpa THEN
            v_calc_gpa := reg_constants_pkg.c_max_gpa;
        END IF;

        p_new_gpa := v_calc_gpa;

        UPDATE students
           SET gpa = p_new_gpa
         WHERE student_id = p_student_id;

        g_gpa_updates_cnt := g_gpa_updates_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_act_gpa_update,
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA updated: ' || TO_CHAR(p_old_gpa, 'FM0.00')
                            || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- -------------------------------------------
    -- Routine : print_session_summary
    -- Purpose : Prints session start, semester, and action counters
    -- Params  : None
    -- Rules   : R9
    -- -------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS.FF2'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || NVL(g_current_semester, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled_cnt
                             || ', Rejected ' || g_rejected_cnt
                             || ', Scores saved ' || g_scores_saved_cnt
                             || ', Scores rejected ' || g_scores_rej_cnt
                             || ', GPA updates ' || g_gpa_updates_cnt);
    END print_session_summary;

    -- -------------------------------------------
    -- Routine : reset_session
    -- Purpose : Resets all session counters to zero
    -- Params  : None
    -- Rules   : R9
    -- -------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updates_cnt  := 0;
    END reset_session;

BEGIN
    g_session_start    := SYSTIMESTAMP;
    g_current_semester := '2026-2027 Semester';

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/

