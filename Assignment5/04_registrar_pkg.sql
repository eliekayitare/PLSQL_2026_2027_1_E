
CREATE OR REPLACE PACKAGE registrar_pkg AS
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
    g_enrolled_cnt       PLS_INTEGER := 0;
    g_rejected_cnt       PLS_INTEGER := 0;
    g_scores_saved_cnt   PLS_INTEGER := 0;
    g_scores_rej_cnt     PLS_INTEGER := 0;
    g_gpa_updated_cnt    PLS_INTEGER := 0;
    g_session_started_at TIMESTAMP;
    g_current_semester   VARCHAR2(50);

    /*
    Purpose: Insert one audit entry into REGISTRAR_LOG
    Parameters: p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER, p_details IN VARCHAR2
    Rules: R8, R9
    */
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id, details, logged_by, logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE
        );
    END log_action;

    /*
    Purpose: Evaluate enrollment eligibility in required rule order
    Parameters: p_student_id IN NUMBER, p_course_id IN NUMBER
    Rules: R1, R2, R3, R4
    */
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_student_status students.status%TYPE;
        v_student_gpa    students.gpa%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_dup_cnt        NUMBER;
        v_seats          NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF NVL(v_student_status, '') <> reg_constants_pkg.c_status_active THEN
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

        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+5[0-9]{2}$')
           AND NVL(v_student_gpa, 0) < reg_constants_pkg.c_grad_min_gpa THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    /*
    Purpose: Enroll student by course ID
    Parameters: p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    Rules: R1, R2, R3, R4, R8, R9
    */
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_reason      VARCHAR2(100);
        v_course_code courses.course_code%TYPE;
        v_stu_name    VARCHAR2(200);
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason <> 'OK' THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_reason;
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                p_course_id,
                p_message
            );
            RETURN;
        END IF;

        INSERT INTO enrollments (
            student_id, course_id, status
        ) VALUES (
            p_student_id, p_course_id, reg_constants_pkg.c_status_active
        );

        SELECT course_code INTO v_course_code
        FROM courses WHERE course_id = p_course_id;

        v_stu_name := reg_util_pkg.student_name(p_student_id);
        g_enrolled_cnt := g_enrolled_cnt + 1;
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';

        log_action(
            reg_constants_pkg.c_act_enroll,
            p_student_id,
            p_course_id,
            p_message
        );
    END enroll_student;

    /*
    Purpose: Enroll student by course code via ID overload
    Parameters: p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    Rules: R1, R2, R3, R4, R8, R9
    */
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        enroll_student(p_student_id, v_course_id, p_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                NULL,
                p_message || ' (' || p_course_code || ')'
            );
    END enroll_student;

    /*
    Purpose: Validate, round, and save enrollment score
    Parameters: p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    Rules: R5, R6, R8, R9
    */
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(5);
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: Invalid score';
            log_action(
                reg_constants_pkg.c_act_score_rej,
                v_student_id,
                v_course_id,
                'Enrollment ' || p_enrollment_id || ' score ' || NVL(TO_CHAR(p_score), 'NULL') || ' rejected'
            );
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_act_score,
            v_student_id,
            v_course_id,
            'Enrollment ' || p_enrollment_id || ' -> ' || p_message
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected: Enrollment not found';
            log_action(
                reg_constants_pkg.c_act_score_rej,
                NULL,
                NULL,
                'Enrollment ' || p_enrollment_id || ' not found'
            );
    END record_score;

    /*
    Purpose: Recalculate student GPA when graded scores exist
    Parameters: p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    Rules: R7, R8, R9
    */
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score   NUMBER;
        v_graded_cnt  NUMBER;
        v_raw_gpa     NUMBER;
    BEGIN
        SELECT gpa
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
        p_new_gpa := LEAST(v_raw_gpa, reg_constants_pkg.c_gpa_max);

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        g_gpa_updated_cnt := g_gpa_updated_cnt + 1;

        log_action(
            reg_constants_pkg.c_act_gpa_update,
            p_student_id,
            NULL,
            'GPA ' || TO_CHAR(NVL(p_old_gpa, 0), 'FM990.00') || ' -> ' || TO_CHAR(p_new_gpa, 'FM990.00')
        );
    END recalculate_gpa;

    /*
    Purpose: Display session counters and start timestamp without DB writes
    Parameters: None
    Rules: R9
    */
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Session started at: ' || TO_CHAR(g_session_started_at, 'YYYY-MM-DD HH24:MI:SS.FF2'));
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled ' || g_enrolled_cnt ||
            ', Rejected ' || g_rejected_cnt ||
            ', Scores saved ' || g_scores_saved_cnt ||
            ', Scores rejected ' || g_scores_rej_cnt ||
            ', GPA updates ' || g_gpa_updated_cnt
        );
    END print_session_summary;

    /*
    Purpose: Reset session counters to zero
    Parameters: None
    Rules: R9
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
    g_session_started_at := SYSTIMESTAMP;
    BEGIN
        SELECT MAX(semester)
        INTO g_current_semester
        FROM courses;
    EXCEPTION
        WHEN OTHERS THEN
            g_current_semester := 'Current';
    END;
    g_current_semester := NVL(g_current_semester, 'Current');
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/