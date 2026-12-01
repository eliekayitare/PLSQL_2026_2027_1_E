-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll (function), log_action (procedure),
--           session counters, session start time, current semester
-- Depends : reg_constants_pkg, reg_util_pkg, table REGISTRAR_LOG
-- Author  : Samuella | ID: 28288
SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE registrar_pkg AS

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

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    g_started          TIMESTAMP;
    g_semester         courses.semester%TYPE;
    g_enrolled         NUMBER := 0;
    g_enroll_rejected  NUMBER := 0;
    g_scores_saved     NUMBER := 0;
    g_scores_rejected  NUMBER := 0;
    g_gpa_updates      NUMBER := 0;

    -- PRIVATE: log_action
    -- Purpose : write ONE row to REGISTRAR_LOG
    -- Params  : p_action     - one of the five action names (constants)
    --           p_student_id - student concerned (may be NULL)
    --           p_course_id  - course concerned (may be NULL)
    --           p_details    - short text, cut to 400 characters
    -- Rules   : R8 (every action is logged); R9 (no COMMIT here)
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER,
                         p_details    IN VARCHAR2) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
                SUBSTR(p_details, 1, 400));
    END log_action;

    -- PRIVATE: can_enroll
    -- Purpose : check the enrollment rules in a fixed order
    -- Params  : p_student_id, p_course_id
    -- Returns : 'OK' or the FIRST failing rule:
    --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
    --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
    -- Rules   : R1, R2, R3, R4
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status students.status%TYPE;
        v_gpa    students.gpa%TYPE;
        v_code   courses.course_code%TYPE;
        v_count  NUMBER;
        v_level  NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) / 100) * 100;

        IF v_level = reg_constants_pkg.c_advanced_level
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- PUBLIC: enroll_student (by course ID)
    -- Purpose : enroll a student if every rule passes, otherwise reject
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules   : R1-R4 (via can_enroll), R8 (logged), R9 (no COMMIT)
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2) IS
        v_reason VARCHAR2(30);
        v_code   courses.course_code%TYPE;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason = 'OK' THEN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                     enrollment_date, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                    SYSDATE, reg_constants_pkg.c_enrollment_active);

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                       'Enrolled in ' || v_code || ' (' || g_semester || ')');

            g_enrolled := g_enrolled + 1;
            p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                          || ' in ' || v_code || ' (' || g_semester || ')';
        ELSE
            log_action(reg_constants_pkg.c_act_enroll_rejected,
                       p_student_id, p_course_id, v_reason);

            g_enroll_rejected := g_enroll_rejected + 1;
            p_message         := 'Rejected: ' || v_reason;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            g_enroll_rejected := g_enroll_rejected + 1;
            p_message := 'Rejected: UNEXPECTED ERROR - ' || SQLERRM;
    END enroll_student;

    -- PUBLIC: enroll_student (by course code)
    -- Purpose : find the course ID from the code, then CALL the ID version
    --           (the enrollment logic exists only once)
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Note    : an unknown code gives a NULL course ID, which the ID version
    --           reports as COURSE NOT FOUND (after the student check, so the
    --           rule order stays the same)
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO   v_course_id
            FROM   courses
            WHERE  course_code = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := NULL;
        END;

        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- PUBLIC: record_score
    -- Purpose : validate a score, round it, find its letter grade, save it
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules   : R5 (range 0-100, rounded to 0.5), R6 (letter grade),
    --           R8 (logged), R9 (no COMMIT)
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_student enrollments.student_id%TYPE;
        v_course  enrollments.course_id%TYPE;
        v_old     enrollments.score%TYPE;
        v_rounded NUMBER;
        v_grade   VARCHAR2(2);
    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student, v_course, v_old
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                           'ENROLLMENT NOT FOUND: ' || p_enrollment_id);
                g_scores_rejected := g_scores_rejected + 1;
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            log_action(reg_constants_pkg.c_act_score_rejected, v_student, v_course,
                       'SCORE OUT OF RANGE: ' || NVL(TO_CHAR(p_score), 'NULL'));
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: SCORE OUT OF RANGE';
            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET    score = v_rounded,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        log_action(reg_constants_pkg.c_act_score, v_student, v_course,
                   'Score ' || NVL(TO_CHAR(v_old, 'FM990.0'), 'none')
                   || ' -> ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')');

        g_scores_saved := g_scores_saved + 1;
        p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
    END record_score;

    -- PUBLIC: recalculate_gpa
    -- Purpose : GPA = average of the graded scores / 25, rounded to 2
    --           decimals, never above the maximum; only when at least one
    --           course is graded
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Returns : both NULL if the student does not exist; new = old when
    --           nothing is graded (nothing is changed or logged then)
    -- Rules   : R7, R8 (logged), R9 (no COMMIT)
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_graded NUMBER;
        v_avg    NUMBER;
    BEGIN
        BEGIN
            SELECT gpa
            INTO   p_old_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        SELECT COUNT(score), AVG(score)
        INTO   v_graded, v_avg
        FROM   enrollments
        WHERE  student_id = p_student_id;

        IF v_graded = 0 THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                           reg_constants_pkg.c_gpa_max);

        UPDATE students
        SET    gpa = p_new_gpa
        WHERE  student_id = p_student_id;

        log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                   'GPA ' || TO_CHAR(p_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));

        g_gpa_updates := g_gpa_updates + 1;
    END recalculate_gpa;

    -- PUBLIC: print_session_summary
    -- Purpose : print the session counters and the session start time
    --           (reads package variables only, writes nothing to the database)
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Registrar Session Summary =====');
        DBMS_OUTPUT.PUT_LINE('Session started   : ' || TO_CHAR(g_started, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester          : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Students enrolled : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || g_enroll_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved      : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected   : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates       : ' || g_gpa_updates);
        DBMS_OUTPUT.PUT_LINE('=====================================');
    END print_session_summary;

    -- PUBLIC: reset_session
    -- Purpose : set every session counter back to zero
    --           (the session start time is kept)
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_enroll_rejected := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

BEGIN
    g_started := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO   g_semester
    FROM   courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM user_errors
WHERE name = 'REGISTRAR_PKG'
ORDER BY type, sequence;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

BEGIN
    registrar_pkg.print_session_summary;
END;
/
