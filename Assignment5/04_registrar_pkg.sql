-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE registrar_pkg IS

    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2);

    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2);

    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2);

    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER);

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/
SHOW ERRORS PACKAGE registrar_pkg

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    c_ok                  CONSTANT VARCHAR2(30) := 'OK';
    c_student_not_found   CONSTANT VARCHAR2(30) := 'STUDENT NOT FOUND';
    c_student_not_active  CONSTANT VARCHAR2(30) := 'STUDENT NOT ACTIVE';
    c_course_not_found    CONSTANT VARCHAR2(30) := 'COURSE NOT FOUND';
    c_already_enrolled    CONSTANT VARCHAR2(30) := 'ALREADY ENROLLED';
    c_course_full         CONSTANT VARCHAR2(30) := 'COURSE FULL';
    c_gpa_too_low         CONSTANT VARCHAR2(30) := 'GPA TOO LOW';
    c_enrollment_missing  CONSTANT VARCHAR2(30) := 'ENROLLMENT NOT FOUND';

    g_enrolled            PLS_INTEGER := 0;
    g_rejected            PLS_INTEGER := 0;
    g_scores_saved        PLS_INTEGER := 0;
    g_scores_rejected     PLS_INTEGER := 0;
    g_gpa_updates         PLS_INTEGER := 0;
    g_session_start       TIMESTAMP WITH TIME ZONE;
    g_semester            courses.semester%TYPE;

    -- -------------------------------------------
    -- log_action (PRIVATE)
    -- Purpose : write one row to REGISTRAR_LOG
    -- Params  : p_action, p_student_id, p_course_id, p_details (all IN)
    -- Rules   : R8 ; R9 (no COMMIT - the caller decides)
    -- -------------------------------------------
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER,
                         p_details    IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400));
    END log_action;

    -- -------------------------------------------
    -- can_enroll (PRIVATE)
    -- Purpose : check if a student may join a course
    -- Params  : p_student_id IN, p_course_id IN
    -- Returns : 'OK' or the first failing rule
    -- Rules   : R1, R2, R3, R4 (in this order: STUDENT NOT FOUND,
    --           STUDENT NOT ACTIVE, COURSE NOT FOUND, ALREADY ENROLLED,
    --           COURSE FULL, GPA TOO LOW)
    -- -------------------------------------------
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status  students.status%TYPE;
        v_gpa     students.gpa%TYPE;
        v_code    courses.course_code%TYPE;
        v_count   PLS_INTEGER;
        v_level   NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN c_student_not_found;
        END;

        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
            RETURN c_student_not_active;
        END IF;

        BEGIN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN c_course_not_found;
        END;

        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN c_already_enrolled;
        END IF;

        IF NVL(reg_util_pkg.seats_left(p_course_id), 0) <= 0 THEN
            RETURN c_course_full;
        END IF;

        v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'))
                         / reg_constants_pkg.c_level_size)
                   * reg_constants_pkg.c_level_size;

        IF v_level = reg_constants_pkg.c_restricted_level
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
            RETURN c_gpa_too_low;
        END IF;

        RETURN c_ok;
    END can_enroll;

    -- -------------------------------------------
    -- enroll_student (by course ID)
    -- Purpose : enroll a student in a course, or reject with a reason
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules   : R1-R4 (through can_enroll), R8 (log), R9 (no COMMIT)
    -- -------------------------------------------
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2) IS
        v_result  VARCHAR2(30);
        v_new_id  enrollments.enrollment_id%TYPE;
        v_code    courses.course_code%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = c_ok THEN
            SELECT NVL(MAX(enrollment_id), 0) + 1
            INTO   v_new_id
            FROM   enrollments;

            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
            VALUES (v_new_id, p_student_id, p_course_id, SYSDATE,
                    reg_constants_pkg.c_enrollment_active);

            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_code || ' (' || g_semester || ')';

            log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
                       p_message || ' - enrollment_id ' || v_new_id);
            g_enrolled := g_enrolled + 1;
        ELSE
            p_message := 'Rejected: ' || v_result;
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id,
                       p_message);
            g_rejected := g_rejected + 1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END enroll_student;

    -- -------------------------------------------
    -- enroll_student (by course code)
    -- Purpose : find the course ID from its code, then call the ID version
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Rules   : COURSE NOT FOUND when the code does not exist ; R8, R9
    -- -------------------------------------------
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO   v_course_id
            FROM   courses
            WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ' || c_course_not_found;
                log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
                           p_message || ' (code ' || p_course_code || ')');
                g_rejected := g_rejected + 1;
                RETURN;
        END;

        enroll_student(p_student_id => p_student_id,
                       p_course_id  => v_course_id,
                       p_message    => p_message);
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END enroll_student;

    -- -------------------------------------------
    -- record_score
    -- Purpose : save a score and its letter grade for one enrollment
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules   : R5 (range + rounding), R6 (grade), R8 (log), R9
    -- -------------------------------------------
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_student_id  enrollments.student_id%TYPE;
        v_course_id   enrollments.course_id%TYPE;
        v_old_score   enrollments.score%TYPE;
        v_new_score   NUMBER;
        v_grade       VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student_id, v_course_id, v_old_score
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ' || c_enrollment_missing;
                log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                           p_message || ' (enrollment_id ' || p_enrollment_id || ')');
                g_scores_rejected := g_scores_rejected + 1;
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                         || ' must be between ' || reg_constants_pkg.c_score_min
                         || ' and ' || reg_constants_pkg.c_score_max
                         || ', score unchanged (' || NVL(TO_CHAR(v_old_score), 'Not graded') || ')';
            log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
                       p_message || ' - enrollment_id ' || p_enrollment_id);
            g_scores_rejected := g_scores_rejected + 1;
            RETURN;
        END IF;

        v_new_score := reg_util_pkg.round_score(p_score);
        v_grade     := reg_util_pkg.letter_grade(v_new_score);

        UPDATE enrollments
        SET    score = v_new_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || TO_CHAR(v_new_score) || ' (' || v_grade || ')';

        log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id,
                   'enrollment_id ' || p_enrollment_id || ': '
                   || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || TO_CHAR(v_new_score)
                   || ' (' || v_grade || ')');
        g_scores_saved := g_scores_saved + 1;
    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Error: ' || SQLERRM;
    END record_score;

    -- -------------------------------------------
    -- recalculate_gpa
    -- Purpose : recalculate and store a student's GPA
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Rules   : R7 (avg / 25, 2 decimals, max 4.00, only when at least
    --           one course is graded), R8 (log), R9
    -- -------------------------------------------
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_graded  PLS_INTEGER;
        v_avg     NUMBER;
    BEGIN
        SELECT gpa
        INTO   p_old_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        SELECT COUNT(score), AVG(score)
        INTO   v_graded, v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        IF v_graded = 0 THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_decimals),
                           reg_constants_pkg.c_gpa_max);

        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
                   'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                   || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00')
                   || ' (' || v_graded || ' graded courses)');
        g_gpa_updates := g_gpa_updates + 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- -------------------------------------------
    -- print_session_summary
    -- Purpose : print the session counters and the session start time
    -- Params  : none
    -- Rules   : reads package state only, writes nothing to the database
    -- -------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('----- Registrar session summary -----');
        DBMS_OUTPUT.PUT_LINE('Session started  : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester         : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled         : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected         : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
        DBMS_OUTPUT.PUT_LINE('-------------------------------------');
    END print_session_summary;

    -- -------------------------------------------
    -- reset_session
    -- Purpose : set all session counters back to zero
    -- Params  : none
    -- Rules   : package state only, no data change
    -- -------------------------------------------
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
        INTO   g_semester
        FROM  (SELECT semester, COUNT(*) AS n
               FROM   courses
               WHERE  semester IS NOT NULL
               GROUP BY semester
               ORDER BY n DESC, semester DESC)
        WHERE  ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_semester := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/
SHOW ERRORS PACKAGE BODY registrar_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';

PROMPT ===== README question 2: first call vs second call in the same session =====

BEGIN
    DBMS_OUTPUT.PUT_LINE('First call in this session:');
    registrar_pkg.print_session_summary;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('Second call in the same session:');
    registrar_pkg.print_session_summary;
END;
/