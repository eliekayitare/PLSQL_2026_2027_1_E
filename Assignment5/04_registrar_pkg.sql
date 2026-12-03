-- ============================================================================
-- SCRIPT  : 04_registrar_pkg.sql
-- PURPOSE : Phase 3 - Core Transactional Package (registrar_pkg)
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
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

SHOW ERRORS PACKAGE registrar_pkg;

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ------------------------------------------------------------------------
    -- Private Package State (Session-scoped)
    -- ------------------------------------------------------------------------
    g_enrolled_count        PLS_INTEGER := 0;
    g_enroll_rejected_count PLS_INTEGER := 0;
    g_scores_saved_count    PLS_INTEGER := 0;
    g_scores_rejected_count PLS_INTEGER := 0;
    g_gpa_updated_count     PLS_INTEGER := 0;
    g_session_start         TIMESTAMP WITH TIME ZONE;
    g_current_semester      courses.semester%TYPE;

    -- ===========================================
    -- PROCEDURE: log_action (PRIVATE)
    -- Purpose  : writes one audit row into REGISTRAR_LOG
    -- Params   : p_action IN VARCHAR2, p_student_id IN NUMBER,
    --            p_course_id IN NUMBER, p_details IN VARCHAR2
    -- Rules    : R8, R9 (no COMMIT/ROLLBACK)
    -- ===========================================
    PROCEDURE log_action(p_action     IN VARCHAR2,
                         p_student_id IN NUMBER,
                         p_course_id  IN NUMBER   DEFAULT NULL,
                         p_details    IN VARCHAR2 DEFAULT NULL) IS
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
            p_details,
            USER,
            SYSDATE
        );
    END log_action;

    -- ===========================================
    -- FUNCTION: can_enroll (PRIVATE)
    -- Purpose : validates student and course eligibility rules in order
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : VARCHAR2 ('OK' or first failing rule reason)
    -- Rules   : R1, R2, R3, R4
    -- ===========================================
    FUNCTION can_enroll(p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2 IS
        v_status      students.status%TYPE;
        v_gpa         students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_enrolled    NUMBER;
        v_seats       NUMBER;
        v_level_digit VARCHAR2(1);
    BEGIN
        -- 1. Check student exists
        BEGIN
            SELECT status, gpa
            INTO   v_status, v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2. Rule R1: Student must be Active
        IF v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. Check course exists
        BEGIN
            SELECT course_code
            INTO   v_course_code
            FROM   courses
            WHERE  course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4. Rule R2: Cannot be enrolled twice in the same course
        SELECT COUNT(*)
        INTO   v_enrolled
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    course_id  = p_course_id;

        IF v_enrolled > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. Rule R3: Active enrollments may not exceed max_students
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. Rule R4: 500-level courses require minimum GPA
        v_level_digit := SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1);
        IF v_level_digit = reg_constants_pkg.c_high_level_digit THEN
            IF v_gpa IS NULL OR v_gpa < reg_constants_pkg.c_min_gpa_500level THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';
    END can_enroll;

    -- ===========================================
    -- PROCEDURE: enroll_student (version 1 - by course ID)
    -- Purpose  : enrolls a student in a course or logs rejection
    -- Params   : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    -- Rules    : R1, R2, R3, R4, R8, R9
    -- ===========================================
    PROCEDURE enroll_student(p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2) IS
        v_check       VARCHAR2(50);
        v_course_code courses.course_code%TYPE;
        v_name        VARCHAR2(120);
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN
            SELECT course_code
            INTO   v_course_code
            FROM   courses
            WHERE  course_id = p_course_id;

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status,
                grade,
                score
            ) VALUES (
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                TRUNC(SYSDATE),
                reg_constants_pkg.c_enrollment_active,
                NULL,
                NULL
            );

            v_name := reg_util_pkg.student_name(p_student_id);
            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Enrolled ' || v_name || ' in ' || v_course_code || ' (' || g_current_semester || ')'
            );

            g_enrolled_count := g_enrolled_count + 1;
            p_message := 'Enrolled: ' || v_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';
        ELSE
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_check
            );

            g_enroll_rejected_count := g_enroll_rejected_count + 1;
            p_message := 'Rejected: ' || v_check;
        END IF;
    END enroll_student;

    -- ===========================================
    -- PROCEDURE: enroll_student (version 2 - by course code)
    -- Purpose  : resolves course_id from course_code and delegates to version 1
    -- Params   : p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    -- Rules    : R1, R2, R3, R4, R8, R9
    -- ===========================================
    PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        enroll_student(p_student_id, v_course_id, p_message);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                NULL,
                'COURSE NOT FOUND (' || NVL(TRIM(p_course_code), 'NULL') || ')'
            );
            g_enroll_rejected_count := g_enroll_rejected_count + 1;
            p_message := 'Rejected: COURSE NOT FOUND';
    END enroll_student;

    -- ===========================================
    -- PROCEDURE: record_score
    -- Purpose  : validates, rounds, grades, and saves an enrollment score
    -- Params   : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    -- Rules    : R5, R6, R8, R9
    -- ===========================================
    PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2) IS
        v_student_id    enrollments.student_id%TYPE;
        v_course_id     enrollments.course_id%TYPE;
        v_old_score     enrollments.score%TYPE;
        v_rounded_score NUMBER;
        v_grade         VARCHAR2(2);
    BEGIN
        -- Rule R5: Score must be within allowed range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score THEN
            BEGIN
                SELECT student_id, course_id
                INTO   v_student_id, v_course_id
                FROM   enrollments
                WHERE  enrollment_id = p_enrollment_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_student_id := NULL;
                    v_course_id  := NULL;
            END;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Score ' || NVL(TO_CHAR(p_score), 'NULL') || ' outside range ' ||
                reg_constants_pkg.c_min_score || '-' || reg_constants_pkg.c_max_score
            );
            g_scores_rejected_count := g_scores_rejected_count + 1;
            p_message := 'Rejected, score unchanged';
            RETURN;
        END IF;

        -- Look up enrollment before updating
        BEGIN
            SELECT student_id, course_id, score
            INTO   v_student_id, v_course_id, v_old_score
            FROM   enrollments
            WHERE  enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment ID ' || p_enrollment_id || ' not found'
                );
                g_scores_rejected_count := g_scores_rejected_count + 1;
                p_message := 'Rejected, enrollment not found';
                RETURN;
        END;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade         := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET    score = v_rounded_score,
               grade = v_grade
        WHERE  enrollment_id = p_enrollment_id;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New score: ' || v_rounded_score
        );

        g_scores_saved_count := g_scores_saved_count + 1;
        p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
    END record_score;

    -- ===========================================
    -- PROCEDURE: recalculate_gpa
    -- Purpose  : recalculates student GPA from graded scores and updates if changed
    -- Params   : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    -- Rules    : R7, R8, R9
    -- ===========================================
    PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER) IS
        v_current_gpa students.gpa%TYPE;
        v_avg_score   NUMBER;
        v_calc_gpa    students.gpa%TYPE;
    BEGIN
        BEGIN
            SELECT gpa
            INTO   v_current_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;

        SELECT AVG(score)
        INTO   v_avg_score
        FROM   enrollments
        WHERE  student_id = p_student_id
        AND    score IS NOT NULL;

        -- Rule R7: Recalculated only when at least one course is graded
        IF v_avg_score IS NULL THEN
            p_old_gpa := v_current_gpa;
            p_new_gpa := v_current_gpa;
            RETURN;
        END IF;

        v_calc_gpa := LEAST(
            ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2),
            reg_constants_pkg.c_gpa_max
        );

        p_old_gpa := v_current_gpa;
        p_new_gpa := v_calc_gpa;

        IF v_calc_gpa <> v_current_gpa OR v_current_gpa IS NULL THEN
            UPDATE students
            SET    gpa = v_calc_gpa
            WHERE  student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(v_current_gpa, 'FM990.00'), 'NULL') ||
                ', New GPA: ' || TO_CHAR(v_calc_gpa, 'FM990.00')
            );

            g_gpa_updated_count := g_gpa_updated_count + 1;
        END IF;
    END recalculate_gpa;

    -- ===========================================
    -- PROCEDURE: print_session_summary
    -- Purpose  : prints session start time and all activity counters
    -- Params   : none
    -- Rules    : Session state reporting (no DB writes)
    -- ===========================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Session Summary (' || g_current_semester || ') ---');
        DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS TZR'));
        DBMS_OUTPUT.PUT_LINE(
            'Enrolled ' || g_enrolled_count ||
            ', Rejected ' || g_enroll_rejected_count ||
            ', Scores saved ' || g_scores_saved_count ||
            ', Scores rejected ' || g_scores_rejected_count ||
            ', GPA updates ' || g_gpa_updated_count
        );
    END print_session_summary;

    -- ===========================================
    -- PROCEDURE: reset_session
    -- Purpose  : resets all session activity counters back to zero
    -- Params   : none
    -- Rules    : Session state management
    -- ===========================================
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_count        := 0;
        g_enroll_rejected_count := 0;
        g_scores_saved_count    := 0;
        g_scores_rejected_count := 0;
        g_gpa_updated_count     := 0;
    END reset_session;

-- ----------------------------------------------------------------------------
-- Package Initialization Section (runs once per database session)
-- ----------------------------------------------------------------------------
BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT NVL(MAX(semester), 'Unknown')
    INTO   g_current_semester
    FROM   courses;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/

SHOW ERRORS PACKAGE BODY registrar_pkg;

-- Verification: Call package twice in same session to observe initialization behavior
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- First call in this session ---');
    registrar_pkg.enroll_student(1010, 'CS202', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    DBMS_OUTPUT.PUT_LINE('--- Second call in same session (init does not re-run) ---');
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    registrar_pkg.print_session_summary;
    ROLLBACK;
    registrar_pkg.reset_session;
END;
/
