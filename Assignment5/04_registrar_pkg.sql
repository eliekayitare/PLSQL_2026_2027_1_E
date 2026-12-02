-- ===========================================
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, scores and GPA (R1-R9)
-- Public: enroll_student (2 versions),
-- record_score, recalculate_gpa,
-- print_session_summary, reset_session
-- Author: HIRWA Joshua  ID: 28324
-- ===========================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

-- PACKAGE SPECIFICATION

CREATE OR REPLACE PACKAGE registrar_pkg AS

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    PROCEDURE print_session_summary;

    PROCEDURE reset_session;

END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg;

-- PACKAGE BODY

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session variables
    v_enrolled NUMBER := 0;
    v_rejected NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpa_updates NUMBER := 0;

    v_session_start TIMESTAMP WITH TIME ZONE;
    v_current_semester courses.semester%TYPE;


    -- Purpose: Record registrar activities
    -- Parameters: action, student ID, course ID, details
    -- Rules: R8, R9
    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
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
        )
        VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            SUBSTR(p_details, 1, 400),
            USER,
            SYSDATE
        );
    END log_action;


    -- Purpose: Check enrollment eligibility
    -- Parameters: student ID, course ID
    -- Rules: R1, R2, R3, R4
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2 IS

        v_status students.status%TYPE;
        v_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count NUMBER;
        v_seats NUMBER;
        v_course_level NUMBER;

    BEGIN

        -- Check if student exists
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check student status
        IF v_status IS NULL OR
           v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check if course exists
        BEGIN
            SELECT course_code INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Check duplicate enrollment
        SELECT COUNT(*) INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
        AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Check available seats
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check GPA for advanced courses
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= reg_constants_pkg.c_advanced_level
        AND (v_gpa IS NULL OR
             v_gpa < reg_constants_pkg.c_min_gpa_500) THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- Purpose: Enroll student using course ID
    -- Parameters: student ID, course ID, message
    -- Rules: R1-R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    ) IS

        v_check VARCHAR2(100);
        v_student_name VARCHAR2(120);
        v_course_code courses.course_code%TYPE;

    BEGIN

        v_check := can_enroll(p_student_id, p_course_id);

        IF v_check = 'OK' THEN

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            SELECT course_code INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            )
            VALUES (
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_enrollment_active
            );

            p_message := 'Enrolled: ' || v_student_name
                || ' in ' || v_course_code
                || ' (' || v_current_semester || ')';

            log_action(
                reg_constants_pkg.c_enroll,
                p_student_id,
                p_course_id,
                p_message
            );

            v_enrolled := v_enrolled + 1;

        ELSE

            p_message := 'Rejected: ' || v_check;

            log_action(
                reg_constants_pkg.c_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            v_rejected := v_rejected + 1;

        END IF;

    END enroll_student;


    -- Purpose: Enroll student using course code
    -- Parameters: student ID, course code, message
    -- Rules: R1-R4, R8, R9
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    ) IS

        v_course_id NUMBER;

    BEGIN

        BEGIN
            SELECT course_id INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message := 'Rejected: COURSE NOT FOUND';

                log_action(
                    reg_constants_pkg.c_enroll_rejected,
                    p_student_id,
                    NULL,
                    p_message
                );

                v_rejected := v_rejected + 1;

                RETURN;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- Purpose: Validate and save student score
    -- Parameters: enrollment ID, score, message
    -- Rules: R5, R6, R8, R9
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    ) IS

        v_student_id NUMBER;
        v_course_id NUMBER;
        v_score NUMBER;
        v_grade VARCHAR2(2);

    BEGIN

        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                log_action(
                    reg_constants_pkg.c_score_rejected,
                    NULL,
                    NULL,
                    p_message
                );

                v_scores_rejected := v_scores_rejected + 1;

                RETURN;
        END;

        IF p_score IS NULL
        OR p_score < reg_constants_pkg.c_min_score
        OR p_score > reg_constants_pkg.c_max_score THEN

            p_message := 'Rejected: INVALID SCORE';

            log_action(
                reg_constants_pkg.c_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            v_scores_rejected := v_scores_rejected + 1;

        ELSE

            v_score := reg_util_pkg.round_score(p_score);
            v_grade := reg_util_pkg.letter_grade(v_score);

            UPDATE enrollments
            SET score = v_score,
                grade = v_grade
            WHERE enrollment_id = p_enrollment_id;

            p_message := 'Score saved: '
                || TO_CHAR(v_score, 'FM990.0')
                || ' (' || v_grade || ')';

            log_action(
                reg_constants_pkg.c_score,
                v_student_id,
                v_course_id,
                p_message
            );

            v_scores_saved := v_scores_saved + 1;

        END IF;

    END record_score;


    -- Purpose: Recalculate student GPA
    -- Parameters: student ID, old GPA, new GPA
    -- Rules: R7, R8, R9
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    ) IS

        v_average NUMBER;

    BEGIN

        SELECT gpa INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score) INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
        AND score IS NOT NULL;

        IF v_average IS NOT NULL THEN

            p_new_gpa := ROUND(
                v_average / reg_constants_pkg.c_gpa_divisor,
                2
            );

            IF p_new_gpa > reg_constants_pkg.c_max_gpa THEN
                p_new_gpa := reg_constants_pkg.c_max_gpa;
            END IF;

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_gpa_update,
                p_student_id,
                NULL,
                'GPA updated: '
                || TO_CHAR(p_old_gpa, 'FM0.00')
                || ' to '
                || TO_CHAR(p_new_gpa, 'FM0.00')
            );

            v_gpa_updates := v_gpa_updates + 1;

        ELSE

            p_new_gpa := p_old_gpa;

        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
            DBMS_OUTPUT.PUT_LINE('Student not found');

    END recalculate_gpa;


    -- Purpose: Display session summary
    -- Parameters: None
    -- Rules: R9
    PROCEDURE print_session_summary IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('=== Registrar Session Summary ===');

        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
            TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));

        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled);

        DBMS_OUTPUT.PUT_LINE('Rejected: ' || v_rejected);

        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);

        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);

        DBMS_OUTPUT.PUT_LINE('GPA updates: ' || v_gpa_updates);

    END print_session_summary;


    -- Purpose: Reset session counters
    -- Parameters: None
    -- Rules: R9
    PROCEDURE reset_session IS
    BEGIN

        v_enrolled := 0;
        v_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpa_updates := 0;

    END reset_session;


-- Package initialization
BEGIN

    v_session_start := SYSTIMESTAMP;

    SELECT MAX(semester) INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/

SHOW ERRORS PACKAGE BODY registrar_pkg;