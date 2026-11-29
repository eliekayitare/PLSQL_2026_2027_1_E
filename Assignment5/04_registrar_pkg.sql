-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Main Registrar Module operations.
-- Public  : enroll_student, record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session.
-- Private : can_enroll, log_action and
--           package session state.
-- Name  : Nelia Pius Okumu
-- ID      : 28215
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enroll a student using the course ID.
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Overloaded version: enroll using course code.
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Record and validate a student's score.
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Recalculate a student's GPA.
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Display package session statistics.
    PROCEDURE print_session_summary;

    -- Reset package session counters.
    PROCEDURE reset_session;

END registrar_pkg;
/

-- ===========================================
-- PACKAGE BODY : registrar_pkg
-- Purpose      : Implements enrollment,
--                score, GPA and session
--                management operations.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- =========================================
    -- Private package state
    -- =========================================

    g_students_enrolled   NUMBER := 0;
    g_enrollments_rejected NUMBER := 0;
    g_scores_saved        NUMBER := 0;
    g_scores_rejected     NUMBER := 0;
    g_gpas_updated        NUMBER := 0;

    g_session_start       TIMESTAMP;
    g_current_semester    courses.semester%TYPE;


    -- =========================================
    -- Private procedure: log_action
    -- Purpose : Records Registrar Module
    --           actions in REGISTRAR_LOG.
    -- =========================================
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
            details
        )
        VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details
        );
    END log_action;


    -- =========================================
    -- Private function: can_enroll
    -- Purpose : Checks all enrollment rules in
    --           the required order.
    -- Returns : OK or the first failing rule.
    -- =========================================
    FUNCTION can_enroll(
        p_student_id NUMBER,
        p_course_id  NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status students.status%TYPE;
        v_student_gpa    students.gpa%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_course_exists  NUMBER;
        v_duplicate      NUMBER;
        v_seats          NUMBER;
    BEGIN

        -- R1: Check whether student exists.
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;


        -- R1: Student must be active.
        IF v_student_status <> reg_constants_pkg.c_status_active
           OR v_student_status IS NULL
        THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;


        -- Check whether course exists.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;


        -- R2: No duplicate enrollment.
        SELECT COUNT(*)
        INTO v_duplicate
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_duplicate > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;


        -- R3: Check available seats.
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;


        -- R4: 500-level courses require minimum GPA.
        IF SUBSTR(v_course_code, 3, 1) = '5' THEN

            IF v_student_gpa IS NULL
               OR v_student_gpa < reg_constants_pkg.c_min_gpa_500
            THEN
                RETURN 'GPA TOO LOW';
            END IF;

        END IF;


        RETURN 'OK';

    END can_enroll;


    -- =========================================
    -- Public procedure: enroll_student
    -- Purpose : Enrolls an active student in a
    --           course using course ID.
    -- =========================================
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result      VARCHAR2(100);
        v_course_code courses.course_code%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN

        v_result := can_enroll(
            p_student_id,
            p_course_id
        );

        IF v_result <> 'OK' THEN

            p_message := 'Rejected: ' || v_result;

            g_enrollments_rejected :=
                g_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            RETURN;
        END IF;


        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;


        -- Generate the next enrollment ID.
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
            reg_constants_pkg.c_status_active
        );


        p_message :=
            'Enrolled: ' ||
            reg_util_pkg.student_name(p_student_id) ||
            ' in ' ||
            v_course_code ||
            ' (' ||
            g_current_semester ||
            ')';


        g_students_enrolled :=
            g_students_enrolled + 1;


        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

    END enroll_student;


    -- =========================================
    -- Public overloaded procedure: enroll_student
    -- Purpose : Enrolls a student using course code.
    -- =========================================
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN

        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE course_code = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message := 'Rejected: COURSE NOT FOUND';

                g_enrollments_rejected :=
                    g_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND'
                );

                RETURN;
        END;


        -- Use the ID version so enrollment logic
        -- exists in only one place.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- =========================================
    -- Public procedure: record_score
    -- Purpose : Validates, rounds and stores a
    --           student's score and grade.
    -- =========================================
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id  enrollments.course_id%TYPE;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
    BEGIN

        -- Check score range.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            p_message :=
                'Rejected: INVALID SCORE';

            g_scores_rejected :=
                g_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL,
                NULL,
                'INVALID SCORE'
            );

            RETURN;
        END IF;


        -- Find the enrollment.
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                p_message :=
                    'Rejected: ENROLLMENT NOT FOUND';

                g_scores_rejected :=
                    g_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'ENROLLMENT NOT FOUND'
                );

                RETURN;
        END;


        -- Round before storing.
        v_rounded :=
            reg_util_pkg.round_score(p_score);

        -- Determine the letter grade.
        v_grade :=
            reg_util_pkg.letter_grade(v_rounded);


        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;


        p_message :=
            'Score saved: ' ||
            TO_CHAR(v_rounded) ||
            ' (' ||
            v_grade ||
            ')';


        g_scores_saved :=
            g_scores_saved + 1;


        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

    END record_score;


    -- =========================================
    -- Public procedure: recalculate_gpa
    -- Purpose : Calculates GPA from graded courses
    --           and updates the student's GPA.
    -- =========================================
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_calculated_gpa NUMBER;
        v_count NUMBER;
    BEGIN

        -- Get current GPA.
        BEGIN
            SELECT gpa
            INTO p_old_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_old_gpa := NULL;
                p_new_gpa := NULL;
                RETURN;
        END;


        -- Count graded courses.
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;


        -- GPA is recalculated only when
        -- at least one course is graded.
        IF v_count = 0 THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;


        -- Calculate GPA from average score.
        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;


        v_calculated_gpa :=
            ROUND(
                v_average_score /
                reg_constants_pkg.c_gpa_divisor,
                2
            );


        -- Apply maximum GPA rule.
        IF v_calculated_gpa > reg_constants_pkg.c_gpa_max THEN
            v_calculated_gpa :=
                reg_constants_pkg.c_gpa_max;
        END IF;


        p_new_gpa := v_calculated_gpa;


        -- Update only when GPA actually changes.
        IF (p_old_gpa IS NULL AND p_new_gpa IS NOT NULL)
           OR
           (p_old_gpa IS NOT NULL AND p_new_gpa IS NULL)
           OR
           (p_old_gpa <> p_new_gpa)
        THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;


            g_gpas_updated :=
                g_gpas_updated + 1;


            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' ||
                TO_CHAR(p_new_gpa)
            );

        END IF;

    END recalculate_gpa;


    -- =========================================
    -- Public procedure: print_session_summary
    -- Purpose : Displays package session counters.
    -- =========================================
    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(g_session_start,
                    'YYYY-MM-DD HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' ||
            g_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' ||
            g_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' ||
            g_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' ||
            g_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' ||
            g_gpas_updated
        );

    END print_session_summary;


    -- =========================================
    -- Public procedure: reset_session
    -- Purpose : Resets all session counters.
    -- =========================================
    PROCEDURE reset_session
    IS
    BEGIN

        g_students_enrolled    := 0;
        g_enrollments_rejected := 0;
        g_scores_saved         := 0;
        g_scores_rejected     := 0;
        g_gpas_updated        := 0;

    END reset_session;


    -- =========================================
    -- Package initialization section
    -- Purpose : Runs once when the package is
    --           first referenced in a session.
    -- =========================================
BEGIN

    g_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO g_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        g_current_semester
    );

END registrar_pkg;
/

--Compilation
SET SERVEROUTPUT ON;
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG';
