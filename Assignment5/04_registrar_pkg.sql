SET SERVEROUTPUT ON;

-- ============================================================
-- ASSIGNMENT 5: PHASE 3
-- PACKAGE: REGISTRAR_PKG
-- AUTHOR: Emerance Himbazwe
-- STUDENT ID: 28769
--
-- PURPOSE:
-- Manages student course enrollment, score recording,
-- GPA recalculation, registrar logging, and session state.
--
-- PUBLIC PROCEDURES:
-- 1. enroll_student(p_student_id, p_course_id, p_message)
-- 2. enroll_student(p_student_id, p_course_code, p_message)
-- 3. record_score(p_enrollment_id, p_score, p_message)
-- 4. recalculate_gpa(p_student_id, p_old_gpa, p_new_gpa)
-- 5. print_session_summary
-- 6. reset_session
--
-- ============================================================


-- ============================================================
-- 3.1 PACKAGE SPECIFICATION (6 PTS)
-- Exactly six public procedures
-- ============================================================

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


-- ============================================================
-- 3.2, 3.3 AND 3.4 PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS


    -- ========================================================
    -- PRIVATE SESSION VARIABLES
    -- Purpose: Maintain counters and session information
    -- privately within this package.
    -- ========================================================

    g_students_enrolled       NUMBER := 0;
    g_enrollments_rejected    NUMBER := 0;
    g_scores_saved            NUMBER := 0;
    g_scores_rejected         NUMBER := 0;
    g_gpas_updated            NUMBER := 0;

    g_session_start           TIMESTAMP WITH TIME ZONE;
    g_current_semester        COURSES.SEMESTER%TYPE;


    -- ========================================================
    -- 3.2 PRIVATE FUNCTION: can_enroll
    --
    -- Purpose:
    -- Checks whether a student is allowed to enroll
    -- in a particular course.
    --
    -- Parameters:
    -- p_student_id: Student being enrolled.
    -- p_course_id: Course selected.
    --
    -- Rules:
    -- Checks the six enrollment conditions in the
    -- required order and returns the first failure.
    -- Returns OK when enrollment is allowed.
    -- ========================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status STUDENTS.STATUS%TYPE;
        v_student_gpa    STUDENTS.GPA%TYPE;
        v_course_code    COURSES.COURSE_CODE%TYPE;
        v_count          NUMBER;
        v_seats_left     NUMBER;
        v_course_level   NUMBER;
    BEGIN

        -- 1. Check whether student exists.
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;


        -- 2. Check whether student is active.
        IF v_student_status <> reg_constants_pkg.c_student_status_active
           OR v_student_status IS NULL
        THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;


        -- 3. Check whether course exists.
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;


        -- 4. Check whether student is already enrolled.
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;


        -- 5. Check whether course has available seats.
        v_seats_left := reg_util_pkg.seats_left(p_course_id);

        IF v_seats_left IS NULL OR v_seats_left <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;


        -- 6. Check GPA requirement for 500-level courses.
        v_course_level :=
            TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_level >= 500
           AND NVL(v_student_gpa, 0)
               < reg_constants_pkg.c_500_level_min_gpa
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ========================================================
    -- 3.2 PRIVATE PROCEDURE: log_action
    --
    -- Purpose:
    -- Records registrar activities in REGISTRAR_LOG.
    --
    -- Parameters:
    -- p_action: Type of activity being recorded.
    -- p_student_id: Related student ID.
    -- p_course_id: Related course ID.
    -- p_details: Description of the activity.
    --
    -- Rules:
    -- Uses REGISTRAR_LOG_SEQ to generate the log ID.
    -- Does not commit the transaction.
    -- ========================================================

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


    -- ========================================================
    -- 3.3 PUBLIC PROCEDURE: enroll_student
    -- COURSE ID VERSION
    --
    -- Purpose:
    -- Enrolls a student in a course using its course ID.
    --
    -- Parameters:
    -- p_student_id: Student to enroll.
    -- p_course_id: Course to enroll in.
    -- p_message: Returns the enrollment result.
    --
    -- Rules:
    -- Calls can_enroll before inserting.
    -- Updates the appropriate session counter.
    -- Logs successful and rejected enrollment attempts.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_result       VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code  COURSES.COURSE_CODE%TYPE;
    BEGIN

        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN

            g_enrollments_rejected :=
                g_enrollments_rejected + 1;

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


        -- Get student name.
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);


        -- Get course code.
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;


        -- Insert enrollment.
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            score,
            grade,
            status,
            enrollment_date
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_status_active,
            SYSDATE
        );


        -- Update session counter.
        g_students_enrolled := g_students_enrolled + 1;


        -- Prepare enrollment message.
        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || NVL(g_current_semester, 'Not specified') || ')';


        -- Log successful enrollment.
        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END enroll_student;


    -- ========================================================
    -- 3.3 PUBLIC PROCEDURE: enroll_student
    -- COURSE CODE VERSION
    --
    -- Purpose:
    -- Enrolls a student using a course code instead of ID.
    --
    -- Parameters:
    -- p_student_id: Student to enroll.
    -- p_course_code: Course code selected.
    -- p_message: Returns the enrollment result.
    --
    -- Rules:
    -- Finds the course ID and calls the course ID version.
    -- Returns COURSE NOT FOUND when the code does not exist.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN

        -- Find course ID using course code.
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_enrollments_rejected :=
                    g_enrollments_rejected + 1;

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


        -- Call course ID version.
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ========================================================
    -- 3.3 PUBLIC PROCEDURE: record_score
    --
    -- Purpose:
    -- Validates and records a student's course score.
    --
    -- Parameters:
    -- p_enrollment_id: Enrollment receiving the score.
    -- p_score: Score to record.
    -- p_message: Returns the result of the operation.
    --
    -- Rules:
    -- Validates the enrollment and score range.
    -- Uses REG_UTIL_PKG to round the score and determine grade.
    -- Updates counters and logs the result.
    -- ========================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id  ENROLLMENTS.COURSE_ID%TYPE;
        v_score      NUMBER;
        v_grade      VARCHAR2(2);
    BEGIN

        -- Find enrollment.
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_scores_rejected := g_scores_rejected + 1;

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


        -- Validate score range.
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            g_scores_rejected := g_scores_rejected + 1;

            p_message := 'Rejected: SCORE OUT OF RANGE';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message || ' Score: ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            DBMS_OUTPUT.PUT_LINE(p_message);

            RETURN;
        END IF;


        -- Round score and determine grade.
        v_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_score);


        -- Save score and grade.
        UPDATE enrollments
        SET score = v_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;


        -- Update session counter.
        g_scores_saved := g_scores_saved + 1;


        p_message :=
            'Score saved: ' || TO_CHAR(v_score) ||
            ' (' || v_grade || ')';


        -- Log successful score recording.
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END record_score;


    -- ========================================================
    -- 3.3 PUBLIC PROCEDURE: recalculate_gpa
    --
    -- Purpose:
    -- Recalculates and updates a student's GPA.
    --
    -- Parameters:
    -- p_student_id: Student whose GPA is recalculated.
    -- p_old_gpa: Returns the previous GPA.
    -- p_new_gpa: Returns the recalculated GPA.
    --
    -- Rules:
    -- Uses graded enrollment scores and the GPA divisor
    -- and maximum GPA defined in REG_CONSTANTS_PKG.
    -- Updates the student and logs only when GPA changes.
    -- ========================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_graded_count  NUMBER;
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

                DBMS_OUTPUT.PUT_LINE('Student not found.');

                RETURN;
        END;


        -- Calculate average score.
        SELECT AVG(score), COUNT(score)
        INTO v_average_score, v_graded_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND grade IS NOT NULL
          AND score IS NOT NULL;


        -- Keep existing GPA if no graded courses exist.
        IF v_graded_count = 0 THEN

            p_new_gpa := p_old_gpa;

            DBMS_OUTPUT.PUT_LINE(
                'No graded courses. GPA remains unchanged.'
            );

            RETURN;
        END IF;


        -- Calculate GPA.
        p_new_gpa :=
            LEAST(
                ROUND(
                    v_average_score /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_gpa_max
            );


        -- Update and log only if GPA changes.
        IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            g_gpas_updated := g_gpas_updated + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' ||
                TO_CHAR(p_old_gpa) ||
                ' to ' ||
                TO_CHAR(p_new_gpa)
            );

        END IF;


        DBMS_OUTPUT.PUT_LINE(
            'GPA recalculated for student ' || p_student_id ||
            ': ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ' -> ' || NVL(TO_CHAR(p_new_gpa), 'NULL')
        );

    END recalculate_gpa;


    -- ========================================================
    -- 3.4 PUBLIC PROCEDURE: print_session_summary
    --
    -- Purpose:
    -- Displays registrar activity during the current session.
    --
    -- Parameters:
    -- None.
    --
    -- Rules:
    -- Displays session start time and all five counters.
    -- Does not reset or modify the counters.
    -- ========================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(
                g_session_start,
                'DD-MON-YYYY HH24:MI:SS'
            )
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || g_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || g_enrollments_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || g_scores_saved
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || g_scores_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || g_gpas_updated
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- ========================================================
    -- 3.4 PUBLIC PROCEDURE: reset_session
    --
    -- Purpose:
    -- Resets all registrar session activity counters.
    --
    -- Parameters:
    -- None.
    --
    -- Rules:
    -- Sets all five counters to zero.
    -- Does not reset the session start time.
    -- ========================================================

    PROCEDURE reset_session
    IS
    BEGIN

        g_students_enrolled := 0;
        g_enrollments_rejected := 0;
        g_scores_saved := 0;
        g_scores_rejected := 0;
        g_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters have been reset.'
        );

    END reset_session;


    -- ========================================================
    -- 3.4 PACKAGE INITIALIZATION SECTION
    --
    -- Purpose:
    -- Initializes private session information when the
    -- package is first referenced in a database session.
    --
    -- Rules:
    -- Records the session start time, reads semester
    -- information from COURSES, and prints a load message.
    -- ========================================================

BEGIN

    -- Record session start time.
    g_session_start := SYSTIMESTAMP;


    -- Read semester from COURSES.
    SELECT NVL(MAX(semester), 'Not specified')
    INTO g_current_semester
    FROM courses;


    -- Print initialization message.
    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || g_current_semester
    );

END registrar_pkg;
/

SHOW ERRORS PACKAGE BODY registrar_pkg;