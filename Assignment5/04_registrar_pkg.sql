-- ============================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- FILE: 04_registrar_pkg.sql
-- PURPOSE: Manage student registration, scores, GPA updates,
-- registrar logging, and session statistics.
-- ============================================================


-- ============================================================
-- PACKAGE SPECIFICATION
-- PUBLIC PROCEDURES
-- ============================================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Register a student using a course ID.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Register a student using a course code.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    -- Record and grade a student's score.
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Recalculate a student's GPA.
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    -- Display the current session statistics.
    PROCEDURE print_session_summary;

    -- Reset the session statistics.
    PROCEDURE reset_session;

END registrar_pkg;
/

-- ============================================================
-- PACKAGE BODY
-- PRIVATE VARIABLES AND ROUTINES
-- ============================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session counters
    v_enrolled_count NUMBER := 0;
    v_rejected_count NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated NUMBER := 0;

    -- Private session information
    v_session_start TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP;
    v_current_semester VARCHAR2(20);


    -- --------------------------------------------------------
    -- PRIVATE PROCEDURE: LOG_ACTION
    -- PURPOSE: Record registrar activities in REGISTRAR_LOG.
    -- PARAMETERS: Action, student ID, course ID, and details.
    -- --------------------------------------------------------

    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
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


    -- --------------------------------------------------------
    -- PRIVATE FUNCTION: CAN_ENROLL
    -- PURPOSE: Validate whether a student can register.
    -- PARAMETER: Student ID and course ID.
    -- RETURNS: NULL when allowed, otherwise rejection reason.
    -- VALIDATION ORDER: Follows the assignment requirements.
    -- --------------------------------------------------------

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status students.status%TYPE;
        v_student_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_id courses.course_id%TYPE;
        v_count NUMBER;
    BEGIN

        -- 1. STUDENT NOT FOUND
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2. STUDENT NOT ACTIVE
        IF v_student_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. COURSE NOT FOUND
        BEGIN
            SELECT course_id, course_code
            INTO v_course_id, v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4. ALREADY ENROLLED
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_active;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. COURSE FULL
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. GPA TOO LOW FOR 500-LEVEL COURSES
        IF v_course_code LIKE '%5%'
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_500_level_min_gpa THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN NULL;

    END can_enroll;


    -- ========================================================
    -- PUBLIC PROCEDURE: ENROLL_STUDENT (COURSE ID)
    -- PURPOSE: Register a student using a course ID.
    -- PARAMETERS: Student ID, course ID, and output message.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_reason VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code VARCHAR2(10);
        v_semester VARCHAR2(20);
    BEGIN

        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason IS NOT NULL THEN

            v_rejected_count := v_rejected_count + 1;

            p_message := 'Rejected: ' || v_reason;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_reason
            );

        ELSE

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            SELECT course_code, semester
            INTO v_course_code, v_semester
            FROM courses
            WHERE course_id = p_course_id;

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
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                NULL,
                NULL,
                reg_constants_pkg.c_enrollment_active
            );

            v_enrolled_count := v_enrolled_count + 1;

            p_message :=
                'Enrolled: ' || v_student_name ||
                ' in ' || v_course_code ||
                ' (' || v_semester || ')';

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                p_message
            );

        END IF;

        DBMS_OUTPUT.PUT_LINE(p_message);

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: ENROLL_STUDENT (COURSE CODE)
    -- PURPOSE: Resolve course code and call the ID version.
    -- PARAMETERS: Student ID, course code, and output message.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id NUMBER;
    BEGIN

        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_course_id := -1;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: RECORD_SCORE
    -- PURPOSE: Validate, round, and save a student's score.
    -- PARAMETERS: Enrollment ID, score, and output message.
    -- ========================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id NUMBER;
        v_course_id NUMBER;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
        v_count NUMBER;
    BEGIN

        -- Check whether the enrollment exists.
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
                    p_message
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        -- Validate score boundaries.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            v_scores_rejected := v_scores_rejected + 1;

            p_message := 'Rejected: INVALID SCORE';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;

        END IF;

        -- Round the score and calculate its letter grade.
        v_rounded_score := reg_util_pkg.round_score(p_score);

        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        -- Update the enrollment.
        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        v_scores_saved := v_scores_saved + 1;

        p_message :=
            'Score saved: ' ||
            TO_CHAR(
                v_rounded_score,
                'FM990D0',
                'NLS_NUMERIC_CHARACTERS = ''.,'''
            ) ||
            ' (' || v_grade || ')';

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END record_score;


    -- ========================================================
    -- PUBLIC PROCEDURE: RECALCULATE_GPA
    -- PURPOSE: Calculate and update a student's GPA.
    -- PARAMETERS: Student ID, old GPA, and new GPA.
    -- RULE: Average score divided by the GPA divisor.
    -- ========================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average_score NUMBER;
    BEGIN

        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND status = reg_constants_pkg.c_enrollment_active
          AND score IS NOT NULL;

        IF v_average_score IS NULL THEN
            p_new_gpa := 0;
        ELSE
            p_new_gpa := ROUND(
                LEAST(
                    v_average_score /
                    reg_constants_pkg.c_gpa_divisor,
                    reg_constants_pkg.c_gpa_max
                ),
                2
            );
        END IF;

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        v_gpas_updated := v_gpas_updated + 1;

        log_action(
            reg_constants_pkg.c_log_gpa_update,
            p_student_id,
            NULL,
            'Old GPA: ' || TO_CHAR(p_old_gpa) ||
            ', New GPA: ' || TO_CHAR(p_new_gpa)
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPA updated from ' || TO_CHAR(p_old_gpa) ||
            ' to ' || TO_CHAR(p_new_gpa)
        );

    END recalculate_gpa;


    -- ========================================================
    -- PUBLIC PROCEDURE: PRINT_SESSION_SUMMARY
    -- PURPOSE: Display registrar activity counters.
    -- ========================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_enrolled_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- ========================================================
    -- PUBLIC PROCEDURE: RESET_SESSION
    -- PURPOSE: Reset all session counters.
    -- ========================================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_enrolled_count := 0;
        v_rejected_count := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        v_session_start := SYSTIMESTAMP;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');

    END reset_session;


    -- ========================================================
    -- PACKAGE INITIALIZATION
    -- PURPOSE: Initialize session information when package loads.
    -- ========================================================

BEGIN

    SELECT semester
    INTO v_current_semester
    FROM courses
    WHERE ROWNUM = 1;

    v_session_start := SYSTIMESTAMP;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        v_current_semester := 'UNKNOWN';

        DBMS_OUTPUT.PUT_LINE(
            'registrar_pkg loaded. No semester found.'
        );

END registrar_pkg;
/