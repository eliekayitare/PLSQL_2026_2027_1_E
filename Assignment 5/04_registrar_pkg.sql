
SET SERVEROUTPUT ON;

PROMPT =====================================================
PROMPT ASSIGNMENT 5 - PHASE 3
PROMPT REGISTRAR_PKG
PROMPT =====================================================

-- ===========================================
-- PACKAGE SPECIFICATION
-- Public interface required by Assignment 5.
-- ===========================================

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

-- ===========================================
-- PACKAGE BODY
-- Private validation, logging, state, and logic.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Session state
    v_session_start TIMESTAMP;
    v_current_semester VARCHAR2(100);

    v_students_enrolled NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated NUMBER := 0;


    -- ===========================================
    -- PRIVATE PROCEDURE: log_action
    -- Writes an action to REGISTRAR_LOG.
    -- ===========================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        )
        VALUES (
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
    -- PRIVATE FUNCTION: can_enroll
    -- Returns OK or the first failing rule.
    -- Rules are checked in the required order.
    -- ===========================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    )
        RETURN VARCHAR2
    IS
        v_student_count NUMBER;
        v_student_status VARCHAR2(30);
        v_student_gpa NUMBER;
        v_course_count NUMBER;
        v_course_code VARCHAR2(30);
        v_seats_left NUMBER;
        v_course_level NUMBER;
    BEGIN

        -- 1. Student must exist
        SELECT COUNT(*)
        INTO v_student_count
        FROM students
        WHERE student_id = p_student_id;

        IF v_student_count = 0 THEN
            RETURN 'STUDENT NOT FOUND';
        END IF;

        -- 2. Student must be active
        SELECT status, NVL(gpa, 0)
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        IF v_student_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. Course must exist
        SELECT COUNT(*)
        INTO v_course_count
        FROM courses
        WHERE course_id = p_course_id;

        IF v_course_count = 0 THEN
            RETURN 'COURSE NOT FOUND';
        END IF;

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- 4. No duplicate active enrollment
        SELECT COUNT(*)
        INTO v_course_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_active;

        IF v_course_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. Course must have available seats
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. 500-level course requires minimum GPA
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND v_student_gpa < reg_constants_pkg.c_min_gpa_500
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ===========================================
    -- PUBLIC PROCEDURE: enroll_student by course ID
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code VARCHAR2(30);
        v_enrollment_id NUMBER;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN

            v_enrollments_rejected := v_enrollments_rejected + 1;

            p_message := 'Rejected: ' || v_result;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        -- Get student and course information
        v_student_name := reg_util_pkg.student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- Generate enrollment ID using existing table data
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            v_enrollment_id,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_active
        );

        v_students_enrolled := v_students_enrolled + 1;

        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || v_current_semester || ')';

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END enroll_student;


    -- ===========================================
    -- PUBLIC PROCEDURE: enroll_student by course code
    -- Finds the ID and calls the ID overload.
    -- ===========================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id NUMBER;
    BEGIN

        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_enrollments_rejected := v_enrollments_rejected + 1;

                p_message := 'Rejected: COURSE NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    p_message
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ===========================================
    -- PUBLIC PROCEDURE: record_score
    -- Validate, round, calculate grade and log.
    -- ===========================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id NUMBER;
        v_course_id NUMBER;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN

        -- Validate score range first
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score
        THEN

            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: INVALID SCORE';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL,
                NULL,
                p_message || ' Enrollment ID: ' || p_enrollment_id
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        -- Find enrollment
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_scores_rejected := v_scores_rejected + 1;

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    p_message || ' Enrollment ID: ' || p_enrollment_id
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        -- Round score and calculate letter grade
        v_rounded_score := reg_util_pkg.round_score(p_score);

        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        p_message :=
            'Score saved: ' || v_rounded_score ||
            ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END record_score;


    -- ===========================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- GPA = average active scores / 25
    -- Rounded to 2 decimal places, maximum 4.
    -- ===========================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_student_count NUMBER;
    BEGIN

        SELECT COUNT(*)
        INTO v_student_count
        FROM students
        WHERE student_id = p_student_id;

        IF v_student_count = 0 THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            DBMS_OUTPUT.PUT_LINE('Student not found.');
            RETURN;
        END IF;

        SELECT NVL(gpa, 0)
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND status = reg_constants_pkg.c_enrollment_active
          AND score IS NOT NULL;

        p_new_gpa :=
            LEAST(
                reg_constants_pkg.c_max_gpa,
                ROUND(
                    NVL(v_average_score, 0) /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                )
            );

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        v_gpas_updated := v_gpas_updated + 1;

        log_action(
            reg_constants_pkg.c_log_gpa_update,
            p_student_id,
            NULL,
            'GPA updated from ' || p_old_gpa ||
            ' to ' || p_new_gpa
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPA updated: ' || p_old_gpa ||
            ' -> ' || p_new_gpa
        );

    END recalculate_gpa;


    -- ===========================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- ===========================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' || v_session_start);
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_students_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_enrollments_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);
        DBMS_OUTPUT.PUT_LINE('===================================');
    END print_session_summary;


    -- ===========================================
    -- PUBLIC PROCEDURE: reset_session
    -- Resets the session counters only.
    -- ===========================================

    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session;


    -- ===========================================
    -- PACKAGE INITIALIZATION
    -- Runs when package state is first initialized
    -- in the database session.
    -- ===========================================

BEGIN
    v_session_start := SYSTIMESTAMP;

    BEGIN
        SELECT semester
        INTO v_current_semester
        FROM courses
        WHERE course_id = (
            SELECT MIN(course_id)
            FROM courses
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_current_semester := 'Unknown Semester';
    END;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/
