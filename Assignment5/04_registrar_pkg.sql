SET SERVEROUTPUT ON;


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
    -- Private session state
    g_session_start      TIMESTAMP := SYSTIMESTAMP;
    g_current_semester   VARCHAR2(50);
    g_enrolled_cnt       PLS_INTEGER := 0;
    g_rejected_cnt       PLS_INTEGER := 0;
    g_scores_saved_cnt   PLS_INTEGER := 0;
    g_scores_rejected_cnt PLS_INTEGER := 0;
    g_gpa_updates_cnt    PLS_INTEGER := 0;

    -- Private helper: write a row to REGISTRAR_LOG
    -- Parameters: p_action, p_student_id, p_course_id, p_details
    -- Rules: R8, R9 (no COMMIT/ROLLBACK)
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

    -- Private helper: evaluate enrollment eligibility in required order
    -- Parameters: p_student_id, p_course_id
    -- Rules: R1, R2, R3, R4 (via reg_constants_pkg and reg_util_pkg)
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status        students.status%TYPE;
        v_gpa           students.gpa%TYPE;
        v_course_code   courses.course_code%TYPE;
        v_max_students  courses.max_students%TYPE;
        v_active_cnt    NUMBER := 0;
        v_dup_cnt       NUMBER := 0;
        v_seats_left    NUMBER;
        v_level_num     NUMBER;
        v_digits        VARCHAR2(20);
    BEGIN
        BEGIN
            SELECT status, NVL(gpa, 0)
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code, max_students
            INTO   v_course_code, v_max_students
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO   v_dup_cnt
        FROM   enrollments
        WHERE  student_id = p_student_id
          AND  course_id  = p_course_id;

        IF v_dup_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        SELECT COUNT(*)
        INTO   v_active_cnt
        FROM   enrollments
        WHERE  course_id = p_course_id
          AND  status    = reg_constants_pkg.c_status_active;

        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF v_active_cnt >= v_max_students OR NVL(v_seats_left, 0) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Detect 500-level or higher course (e.g. CS501 -> 501 >= 500)
        v_digits := REGEXP_SUBSTR(v_course_code, '[0-9]+');
        IF v_digits IS NOT NULL THEN
            v_level_num := TO_NUMBER(v_digits);
            IF v_level_num >= 500 AND v_gpa < reg_constants_pkg.c_min_gpa_500_level THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- Purpose: Enroll a student by student_id and course_id
    -- Parameters: p_student_id (IN), p_course_id (IN), p_message (OUT)
    -- Rules: R1-R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check       VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_semester    courses.semester%TYPE;
        v_name        VARCHAR2(200);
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

        SELECT course_code, NVL(semester, g_current_semester)
        INTO   v_course_code, v_semester
        FROM   courses
        WHERE  course_id = p_course_id;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO   v_next_id
        FROM   enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            status
        ) VALUES (
            v_next_id,
            p_student_id,
            p_course_id,
            reg_constants_pkg.c_status_active
        );

        v_name := reg_util_pkg.student_name(p_student_id);
        p_message := 'Enrolled: ' || v_name || ' in ' || v_course_code || ' (' || v_semester || ')';
        g_enrolled_cnt := g_enrolled_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_act_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    END enroll_student;

    -- Purpose: Enroll a student by student_id and course_code (delegates to ID version)
    -- Parameters: p_student_id (IN), p_course_code (IN), p_message (OUT)
    -- Rules: R1-R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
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
    END enroll_student;

    -- Purpose: Validate, round, and store a course score and letter grade
    -- Parameters: p_enrollment_id (IN), p_score (IN), p_message (OUT)
    -- Rules: R5, R6, R8, R9
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id
            INTO   v_student_id, v_course_id
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(
                    p_action     => reg_constants_pkg.c_act_score_rej,
                    p_student_id => NULL,
                    p_course_id  => NULL,
                    p_details    => p_message || ' (ID=' || p_enrollment_id || ')'
                );
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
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
        SET    score = v_rounded,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';

        log_action(
            p_action     => reg_constants_pkg.c_act_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => p_message || ' on enrollment ' || p_enrollment_id
        );
    END record_score;

    -- Purpose: Recalculate student GPA from graded scores when at least one score exists
    -- Parameters: p_student_id (IN), p_old_gpa (OUT), p_new_gpa (OUT)
    -- Rules: R7, R8, R9
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg_score   NUMBER;
        v_graded_cnt  NUMBER := 0;
        v_calc_gpa    NUMBER;
    BEGIN
        SELECT NVL(gpa, 0)
        INTO   p_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        SELECT COUNT(score), AVG(score)
        INTO   v_graded_cnt, v_avg_score
        FROM   enrollments
        WHERE  student_id = p_student_id
          AND  score IS NOT NULL;

        IF v_graded_cnt = 0 OR v_avg_score IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_calc_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
        IF v_calc_gpa > reg_constants_pkg.c_gpa_max THEN
            v_calc_gpa := reg_constants_pkg.c_gpa_max;
        END IF;

        p_new_gpa := v_calc_gpa;

        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        g_gpa_updates_cnt := g_gpa_updates_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_act_gpa_update,
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'GPA updated from ' || TO_CHAR(p_old_gpa, 'FM990.00') ||
                            ' to ' || TO_CHAR(p_new_gpa, 'FM990.00')
        );
    END recalculate_gpa;

    -- Purpose: Print session start time and activity counters without writing to DB
    -- Parameters: None
    -- Rules: Session summary requirement
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Registrar Session Summary ---');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester        : ' || NVL(g_current_semester, 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates_cnt);
    END print_session_summary;

    -- Purpose: Reset all session counters back to zero
    -- Parameters: None
    -- Rules: Session reset requirement
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt        := 0;
        g_rejected_cnt        := 0;
        g_scores_saved_cnt    := 0;
        g_scores_rejected_cnt := 0;
        g_gpa_updates_cnt     := 0;
    END reset_session;

BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
        INTO   g_current_semester
        FROM   courses
        WHERE  semester IS NOT NULL
          AND  ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Unknown Semester';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/