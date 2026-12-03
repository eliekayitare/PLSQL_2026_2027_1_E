-- ============================================================================
-- SCRIPT  : 04_registrar_pkg.sql
-- PURPOSE : Core Registrar Module 2.0 package (enrollment, scoring, GPA, session state)
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R1, R2, R3, R4, R5, R6, R7, R8, R9
-- ============================================================================

-- ============================================================================
-- PACKAGE : registrar_pkg (Specification)
-- Purpose : Enrollment, scores, GPA recalculation, and session tracking (R1-R9)
-- Public  : enroll_student (2 versions), record_score, recalculate_gpa,
--           print_session_summary, reset_session
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE registrar_pkg IS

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

-- ============================================================================
-- PACKAGE : registrar_pkg (Body)
-- Purpose : Implements enrollment validation, audit logging, session counters,
--           and package initialization without COMMIT/ROLLBACK (Rule R9)
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- ------------------------------------------------------------------------
    -- Private Session State Variables
    -- ------------------------------------------------------------------------
    g_enrolled_cnt     NUMBER := 0;
    g_rejected_cnt     NUMBER := 0;
    g_scores_saved_cnt NUMBER := 0;
    g_scores_rej_cnt   NUMBER := 0;
    g_gpa_updated_cnt  NUMBER := 0;
    g_session_start    TIMESTAMP;
    g_current_semester courses.semester%TYPE;

    -- ------------------------------------------------------------------------
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Inserts one audit record into REGISTRAR_LOG
    -- Params  : p_action, p_student_id, p_course_id, p_details
    -- Rules   : R8, R9
    -- ------------------------------------------------------------------------
    PROCEDURE log_action(
        p_action     IN registrar_log.action%TYPE,
        p_student_id IN registrar_log.student_id%TYPE,
        p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
        p_details    IN registrar_log.details%TYPE DEFAULT NULL
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id, action, student_id, course_id, details, logged_by, logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE
        );
    END log_action;

    -- ------------------------------------------------------------------------
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Evaluates enrollment eligibility rules in strict order:
    --           1. STUDENT NOT FOUND
    --           2. STUDENT NOT ACTIVE (R1)
    --           3. COURSE NOT FOUND
    --           4. ALREADY ENROLLED (R2)
    --           5. COURSE FULL (R3)
    --           6. GPA TOO LOW (R4)
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : VARCHAR2 ('OK' or first failing rule)
    -- Rules   : R1, R2, R3, R4
    -- ------------------------------------------------------------------------
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count       NUMBER;
        v_seats       NUMBER;
    BEGIN
        -- 1 & 2: Check student existence and Active status (R1)
        BEGIN
            SELECT status, gpa
              INTO v_status, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3: Check course existence
        BEGIN
            SELECT course_code
              INTO v_course_code
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4: Check duplicate enrollment (R2)
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id  = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5: Check course capacity via reg_util_pkg.seats_left (R3)
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6: Check GPA requirement for 500-level courses (R4)
        IF REGEXP_LIKE(v_course_code, '5[0-9]{2}')
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_500_gpa THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: enroll_student (Version 1 - by course_id)
    -- Purpose : Validates eligibility, creates Active enrollment, logs outcome
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ------------------------------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id IN  NUMBER,
        p_course_id  IN  NUMBER,
        p_message    OUT VARCHAR2
    ) IS
        v_check        VARCHAR2(50);
        v_student_name VARCHAR2(100);
        v_course_code  courses.course_code%TYPE;
        v_semester     courses.semester%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN
            INSERT INTO enrollments (
                enrollment_id, student_id, course_id, enrollment_date, status, score, grade
            ) VALUES (
                enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
                reg_constants_pkg.c_status_active, NULL, NULL
            );

            v_student_name := reg_util_pkg.student_name(p_student_id);

            SELECT course_code, NVL(semester, g_current_semester)
              INTO v_course_code, v_semester
              FROM courses
             WHERE course_id = p_course_id;

            log_action(
                reg_constants_pkg.c_act_enroll,
                p_student_id,
                p_course_id,
                'Enrolled in ' || v_course_code || ' (' || v_semester || ')'
            );

            g_enrolled_cnt := g_enrolled_cnt + 1;
            p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || v_semester || ')';
        ELSE
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                p_course_id,
                v_check
            );

            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: ' || v_check;
        END IF;
    END enroll_student;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: enroll_student (Version 2 - by course_code)
    -- Purpose : Resolves course_code to course_id and delegates to ID overload
    -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ------------------------------------------------------------------------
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
         WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        enroll_student(p_student_id, v_course_id, p_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            log_action(
                reg_constants_pkg.c_act_enroll_rej,
                p_student_id,
                NULL,
                'COURSE NOT FOUND (' || p_course_code || ')'
            );
            g_rejected_cnt := g_rejected_cnt + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
    END enroll_student;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Validates score bounds, rounds to 0.5, computes letter grade, logs
    -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R5, R6, R8, R9
    -- ------------------------------------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_rounded_score NUMBER;
        v_grade         VARCHAR2(2);
        v_old_score     enrollments.score%TYPE;
        v_student_id    enrollments.student_id%TYPE;
        v_course_id     enrollments.course_id%TYPE;
    BEGIN
        -- Validate score range using constants (Rule R5)
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            BEGIN
                SELECT student_id, course_id
                  INTO v_student_id, v_course_id
                  FROM enrollments
                 WHERE enrollment_id = p_enrollment_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_student_id := NULL;
                    v_course_id  := NULL;
            END;

            log_action(
                reg_constants_pkg.c_act_score_rej,
                v_student_id,
                v_course_id,
                'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            p_message := 'Rejected, score unchanged';
            RETURN;
        END IF;

        -- Fetch existing enrollment details
        BEGIN
            SELECT score, student_id, course_id
              INTO v_old_score, v_student_id, v_course_id
              FROM enrollments
             WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(
                    reg_constants_pkg.c_act_score_rej,
                    NULL,
                    NULL,
                    'Enrollment ID not found: ' || p_enrollment_id
                );
                g_scores_rej_cnt := g_scores_rej_cnt + 1;
                p_message := 'Rejected, enrollment not found';
                RETURN;
        END;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade         := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
           SET score = v_rounded_score,
               grade = v_grade
         WHERE enrollment_id = p_enrollment_id;

        log_action(
            reg_constants_pkg.c_act_score,
            v_student_id,
            v_course_id,
            'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New: ' || v_rounded_score
        );

        g_scores_saved_cnt := g_scores_saved_cnt + 1;
        p_message := 'Score saved: ' || TRIM(TO_CHAR(v_rounded_score, '990.9')) || ' (' || v_grade || ')';
    END record_score;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculates student GPA from graded enrollments and logs updates
    -- Params  : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    -- Rules   : R7, R8, R9
    -- ------------------------------------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_avg            NUMBER;
        v_calculated_gpa NUMBER;
    BEGIN
        SELECT gpa
          INTO p_old_gpa
          FROM students
         WHERE student_id = p_student_id;

        SELECT AVG(score)
          INTO v_avg
          FROM enrollments
         WHERE student_id = p_student_id
           AND score IS NOT NULL;

        -- Rule R7: recalculate only when at least one course is graded
        IF v_avg IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        v_calculated_gpa := LEAST(
            ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
            reg_constants_pkg.c_max_gpa
        );

        IF NVL(v_calculated_gpa, -1) <> NVL(p_old_gpa, -1) THEN
            UPDATE students
               SET gpa = v_calculated_gpa
             WHERE student_id = p_student_id;

            p_new_gpa := v_calculated_gpa;

            log_action(
                reg_constants_pkg.c_act_gpa_upd,
                p_student_id,
                NULL,
                'Old: ' || NVL(TO_CHAR(p_old_gpa, '0.00'), 'NULL') ||
                ', New: ' || TO_CHAR(p_new_gpa, '0.00')
            );

            g_gpa_updated_cnt := g_gpa_updated_cnt + 1;
        ELSE
            p_new_gpa := p_old_gpa;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Prints session start timestamp and in-memory activity counters
    -- Params  : None
    -- Rules   : N/A
    -- ------------------------------------------------------------------------
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Current semester: ' || g_current_semester);
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved_cnt);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rej_cnt);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updated_cnt);
    END print_session_summary;

    -- ------------------------------------------------------------------------
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Resets all session activity counters back to zero
    -- Params  : None
    -- Rules   : N/A
    -- ------------------------------------------------------------------------
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updated_cnt  := 0;
    END reset_session;

-- ----------------------------------------------------------------------------
-- Package Initialization Section (Runs once per database session on first load)
-- ----------------------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
          INTO g_current_semester
          FROM courses
         WHERE semester IS NOT NULL
           AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_current_semester := 'Unknown Semester';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/