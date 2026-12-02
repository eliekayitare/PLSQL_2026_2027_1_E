
SET SERVEROUTPUT ON



DECLARE
    v_count NUMBER;
    v_start NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'ENROLLMENT_SEQ';

    IF v_count = 0 THEN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_start
        FROM   enrollments;
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE enrollment_seq START WITH ' || v_start;
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ created, starts at ' || v_start);
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ already exists');
    END IF;
END;
/


CREATE OR REPLACE PACKAGE registrar_pkg IS

    -- enroll by course ID, e.g. enroll_student(1010, 103, msg)
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2);

    -- enroll by course code, e.g. enroll_student(1001, 'CS101', msg)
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

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- ===========================================
    -- PRIVATE PACKAGE VARIABLES (session state)
    -- They live in memory for the whole session and are
    -- invisible outside this body.
    -- ===========================================
    g_enrolled        NUMBER := 0;   -- students enrolled
    g_rejected        NUMBER := 0;   -- enrollments rejected
    g_scores_saved    NUMBER := 0;   -- scores saved
    g_scores_rejected NUMBER := 0;   -- scores rejected
    g_gpa_updates     NUMBER := 0;   -- GPAs changed
    g_session_start   TIMESTAMP;     -- set in the initialization section
    g_semester        courses.semester%TYPE;  -- set in initialization

    -- -------------------------------------------
    -- PROCEDURE: log_action (PRIVATE)
    -- Purpose : writes one row to REGISTRAR_LOG
    -- Params  : p_action IN, p_student_id IN,
    --           p_course_id IN (default NULL), p_details IN (default NULL)
    -- Rules   : R8 (logged_by and logged_at come from column defaults),
    --           R9 (no COMMIT)
    -- -------------------------------------------
    PROCEDURE log_action(p_action     IN registrar_log.action%TYPE,
                         p_student_id IN registrar_log.student_id%TYPE,
                         p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
                         p_details    IN registrar_log.details%TYPE  DEFAULT NULL)
    IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id,
                                   course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id,
                p_course_id, p_details);
    END log_action;

    -- -------------------------------------------
    -- FUNCTION: can_enroll (PRIVATE)
    -- Purpose : checks every enrollment rule, in a fixed order
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : 'OK' or the first failing rule
    -- Rules   : R1, R2, R3 (via reg_util_pkg.seats_left), R4
    -- -------------------------------------------
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2
    IS
        v_status students.status%TYPE;
        v_gpa    students.gpa%TYPE;
        v_code   courses.course_code%TYPE;
        v_count  NUMBER;
        v_level  NUMBER;
    BEGIN
        -- 1) does the student exist?
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2) R1: only Active students may enroll
        IF NVL(v_status, 'x') <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3) does the course exist?
        BEGIN
            SELECT course_code
            INTO   v_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4) R2: not already enrolled in this course
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5) R3: a free seat must remain (reuse the shared function)
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6) R4: 500-level courses need a minimum GPA
        --    REGEXP_SUBSTR(code, '[0-9]') = first digit, e.g. CS501 -> 5
        v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]'));

        IF v_level = reg_constants_pkg.c_advanced_level
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';   -- every rule passed
    END can_enroll;

    -- -------------------------------------------
    -- PROCEDURE: enroll_student (by course ID)
    -- Purpose : enrolls a student if every rule passes
    -- Params  : p_student_id IN, p_course_id IN, p_message OUT
    -- Rules   : R1-R4 (via can_enroll), R8 (log), R9 (no COMMIT)
    -- -------------------------------------------
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2)
    IS
        v_result VARCHAR2(30);
        v_code   courses.course_code%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN
            SELECT course_code INTO v_code
            FROM   courses
            WHERE  course_id = p_course_id;

            -- new Active enrollment with no grade or score yet
            INSERT INTO enrollments (enrollment_id, student_id, course_id,
                                     enrollment_date, grade, score, status)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
                    TRUNC(SYSDATE), NULL, NULL,
                    reg_constants_pkg.c_status_active);

            log_action(reg_constants_pkg.c_act_enroll, p_student_id,
                       p_course_id, 'Enrolled in ' || v_code);
            g_enrolled := g_enrolled + 1;

            p_message := 'Enrolled: '
                      || reg_util_pkg.student_name(p_student_id)
                      || ' in ' || v_code || ' (' || g_semester || ')';
        ELSE
            -- nothing inserted; record why
            log_action(reg_constants_pkg.c_act_enroll_rej, p_student_id,
                       p_course_id, v_result);
            g_rejected := g_rejected + 1;

            p_message := 'Rejected: ' || v_result;
        END IF;
    END enroll_student;

    -- -------------------------------------------
    -- PROCEDURE: enroll_student (by course code)
    -- Purpose : finds the course ID, then calls the ID version
    --           so the enrollment logic exists only once
    -- Params  : p_student_id IN, p_course_code IN, p_message OUT
    -- Rules   : same as the ID version; R8 when code not found
    -- -------------------------------------------
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2)
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- step 1: code -> ID
        BEGIN
            SELECT course_id
            INTO   v_course_id
            FROM   courses
            WHERE  course_code = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                -- unknown code: reject, log and count it here
                log_action(reg_constants_pkg.c_act_enroll_rej, p_student_id,
                           NULL, 'COURSE NOT FOUND: ' || p_course_code);
                g_rejected := g_rejected + 1;
                p_message  := 'Rejected: COURSE NOT FOUND';
                RETURN;
        END;

        -- step 2: v_course_id is a NUMBER, so this calls the ID version
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    -- -------------------------------------------
    -- PROCEDURE: record_score
    -- Purpose : validates, rounds and saves a score with its grade
    -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
    -- Rules   : R5 (range + rounding), R6 (grade), R8 (log), R9
    -- -------------------------------------------
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2)
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_old_score  enrollments.score%TYPE;
        v_new_score  enrollments.score%TYPE;
        v_grade      enrollments.grade%TYPE;
    BEGIN
        -- look up the enrollment first, only to log who it belongs to
        -- and the old score (stays NULL if the enrollment is missing)
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student_id, v_course_id, v_old_score
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;   -- handled below with SQL%ROWCOUNT
        END;

        -- R5: score must be between 0 and 100
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_act_score_rej, v_student_id,
                       v_course_id, 'Enrollment ' || p_enrollment_id
                       || ': score ' || p_score || ' out of range');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score ' || p_score
                      || ' must be between ' || reg_constants_pkg.c_score_min
                      || ' and ' || reg_constants_pkg.c_score_max;
            RETURN;
        END IF;

        -- R5 rounding and R6 grade, from the shared functions
        v_new_score := reg_util_pkg.round_score(p_score);
        v_grade     := reg_util_pkg.letter_grade(v_new_score);

        UPDATE enrollments
        SET    score = v_new_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        -- no row updated means the enrollment ID does not exist
        IF SQL%ROWCOUNT = 0 THEN
            log_action(reg_constants_pkg.c_act_score_rej, NULL, NULL,
                       'Enrollment ' || p_enrollment_id || ' not found');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment ' || p_enrollment_id
                      || ' not found';
        ELSE
            log_action(reg_constants_pkg.c_act_score, v_student_id,
                       v_course_id, 'Enrollment ' || p_enrollment_id
                       || ': old ' || NVL(TO_CHAR(v_old_score), 'none')
                       || ', new ' || v_new_score);
            g_scores_saved := g_scores_saved + 1;
            p_message := 'Score saved: ' || v_new_score
                      || ' (' || v_grade || ')';
        END IF;
    END record_score;

    -- -------------------------------------------
    -- PROCEDURE: recalculate_gpa
    -- Purpose : recalculates and stores a student's GPA
    -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
    -- Rules   : R7 (formula, max 4.00, only if graded), R8, R9
    -- -------------------------------------------
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER)
    IS
        v_old_gpa students.gpa%TYPE;
        v_new_gpa students.gpa%TYPE;
        v_avg     NUMBER;
        v_graded  NUMBER;
    BEGIN
        -- current GPA (unknown student -> both OUT values NULL)
        BEGIN
            SELECT gpa INTO v_old_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        -- average of graded scores; COUNT(score) skips NULL scores
        SELECT AVG(score), COUNT(score)
        INTO   v_avg, v_graded
        FROM   enrollments
        WHERE  student_id = p_student_id;

        -- R7: nothing graded -> GPA stays as it is
        IF v_graded = 0 THEN
            p_old_gpa := v_old_gpa;
            p_new_gpa := v_old_gpa;
            RETURN;
        END IF;

        -- R7: average / 25, 2 decimals, never above 4.00
        v_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_decimals),
                           reg_constants_pkg.c_gpa_max);

        p_old_gpa := v_old_gpa;
        p_new_gpa := v_new_gpa;

        -- only update and log when the value really changes
        IF v_old_gpa IS NULL OR v_new_gpa <> v_old_gpa THEN
            UPDATE students
            SET    gpa = v_new_gpa
            WHERE  student_id = p_student_id;

            log_action(reg_constants_pkg.c_act_gpa_update, p_student_id,
                       NULL, 'GPA ' || NVL(TO_CHAR(v_old_gpa), 'none')
                       || ' -> ' || v_new_gpa);
            g_gpa_updates := g_gpa_updates + 1;
        END IF;
    END recalculate_gpa;

    -- -------------------------------------------
    -- PROCEDURE: print_session_summary
    -- Purpose : prints this session's counters and start time
    -- Params  : none
    -- Rules   : none (reads package state only, writes nothing)
    -- -------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
        DBMS_OUTPUT.PUT_LINE('Session started  : '
            || TO_CHAR(g_session_start, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Semester         : ' || g_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled         : ' || g_enrolled);
        DBMS_OUTPUT.PUT_LINE('Rejected         : ' || g_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
    END print_session_summary;

    -- -------------------------------------------
    -- PROCEDURE: reset_session
    -- Purpose : sets every counter back to zero
    -- Params  : none
    -- Rules   : none
    -- -------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    END reset_session;

-- ===========================================
-- INITIALIZATION SECTION
-- Runs once per session, the first time anything in the package
-- is used.
-- ===========================================
BEGIN
    g_session_start := SYSTIMESTAMP;

    -- every course in this database shares one semester,
    -- so MAX simply returns it ('Fall 2024')
    SELECT MAX(semester) INTO g_semester
    FROM   courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

-- Both parts must be VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG';