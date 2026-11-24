
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 3: Registrar Package
-- Student ID: 26233
-- =========================================================

-- ---------------------------------------------------------
-- PACKAGE SPECIFICATION
-- ---------------------------------------------------------

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Author: Jarwin Worquie Monboe
    -- Student ID: 26233
    -- Assignment 5: Registrar Module 2.0

    -- Enroll student using course ID
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Overloaded procedure: enroll student using course code
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    -- Record a student's score
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Recalculate student's GPA
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    -- Print registrar session summary
    PROCEDURE print_session_summary;

    -- Reset registrar session counters
    PROCEDURE reset_session;

END registrar_pkg;
/

-- ---------------------------------------------------------
-- PACKAGE BODY
-- ---------------------------------------------------------

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ===========================================
    -- PACKAGE : registrar_pkg
    -- Purpose : Enrollment, scores and GPA (R1-R9)
    -- Author  : Jarwin Worquie Monboe
    -- ID      : 26233
    -- ===========================================

    -- Private session variables
    v_enrolled          NUMBER := 0;
    v_rejected          NUMBER := 0;
    v_scores_saved      NUMBER := 0;
    v_scores_rejected   NUMBER := 0;
    v_gpas_updated      NUMBER := 0;

    v_session_start     TIMESTAMP;
    v_current_semester  VARCHAR2(50);

    -- ===========================================
    -- Private function: can_enroll
    -- Checks eligibility in the required R1-R4 order
    -- ===========================================
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status       students.status%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_seats        NUMBER;
        v_gpa          students.gpa%TYPE;
        v_count        NUMBER;
    BEGIN
        -- Check student existence
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        -- R1: Student must be active
        IF v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check course existence
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        -- R2: No duplicate enrollment
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
        AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- R3: Course must have available seats
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- R4: 500-level courses require GPA of at least 3
        IF REGEXP_LIKE(v_course_code, '[0-9]{3}$')
           AND TO_NUMBER(SUBSTR(v_course_code, -3))
               BETWEEN 500 AND 599
        THEN
            IF NVL(v_gpa, 0) <
               reg_constants_pkg.c_level_500_min_gpa
            THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        RETURN 'OK';

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            -- Check which record was missing
            SELECT COUNT(*)
            INTO v_count
            FROM students
            WHERE student_id = p_student_id;

            IF v_count = 0 THEN
                RETURN 'STUDENT NOT FOUND';
            ELSE
                RETURN 'COURSE NOT FOUND';
            END IF;
    END can_enroll;

    -- ===========================================
    -- Private procedure: log_action
    -- Writes an event to REGISTRAR_LOG (R8)
    -- ===========================================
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

    -- ===========================================
    -- Public procedure: enroll_student by course ID
    -- Applies R1-R4 and logs the result (R8)
    -- ===========================================
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_result        VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code  VARCHAR2(30);
        v_name_exists  NUMBER;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN
            p_message := 'Rejected: ' || v_result;
            v_rejected := v_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            RETURN;
        END IF;

        SELECT first_name || ' ' || last_name
        INTO v_student_name
        FROM students
        WHERE student_id = p_student_id;

        SELECT course_code
        INTO v_course_code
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
            reg_constants_pkg.c_status_active
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code ||
                     ' (' || v_current_semester || ')';

        v_enrolled := v_enrolled + 1;

        log_action(
            reg_constants_pkg.c_action_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

    END enroll_student;

    -- ===========================================
    -- Public procedure: enroll_student by course code
    -- Finds course ID then calls the ID version
    -- ===========================================
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(p_course_code);

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: COURSE NOT FOUND';
            v_rejected := v_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_enroll_rejected,
                p_student_id,
                NULL,
                p_message
            );
    END enroll_student;

    -- ===========================================
    -- Public procedure: record_score
    -- Applies R5 and R6, logs the result (R8)
    -- ===========================================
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
    BEGIN
        SELECT student_id, course_id
        INTO v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_min_score
           OR p_score > reg_constants_pkg.c_max_score
        THEN
            p_message := 'Rejected: INVALID SCORE';
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            RETURN;
        END IF;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' ||
                     TO_CHAR(v_rounded_score) ||
                     ' (' || v_grade || ')';

        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_action_score,
            v_student_id,
            v_course_id,
            p_message
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_message := 'Rejected: ENROLLMENT NOT FOUND';
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_score_rejected,
                NULL,
                NULL,
                p_message
            );
    END record_score;

    -- ===========================================
    -- Public procedure: recalculate_gpa
    -- Applies R7 and logs GPA changes (R8)
    -- ===========================================
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average NUMBER;
        v_count NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT COUNT(*), AVG(score)
        INTO v_count, v_average
        FROM enrollments
        WHERE student_id = p_student_id
        AND score IS NOT NULL;

        p_new_gpa := p_old_gpa;

        IF v_count > 0 THEN
            p_new_gpa := LEAST(
                ROUND(
                    v_average / reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_max_gpa
            );

            IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
                UPDATE students
                SET gpa = p_new_gpa
                WHERE student_id = p_student_id;

                v_gpas_updated := v_gpas_updated + 1;

                log_action(
                    reg_constants_pkg.c_action_gpa,
                    p_student_id,
                    NULL,
                    'GPA changed from ' || p_old_gpa ||
                    ' to ' || p_new_gpa
                );
            END IF;
        END IF;

    END recalculate_gpa;

    -- ===========================================
    -- Public procedure: print_session_summary
    -- Displays current session statistics
    -- ===========================================
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
                             TO_CHAR(v_session_start));
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);
    END print_session_summary;

    -- ===========================================
    -- Public procedure: reset_session
    -- Resets all session counters
    -- ===========================================
    PROCEDURE reset_session
    IS
    BEGIN
        v_enrolled := 0;
        v_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session;

    -- ===========================================
    -- Package initialization section
    -- Runs when package is first referenced
    -- ===========================================
BEGIN
    v_session_start := SYSTIMESTAMP;

    SELECT DISTINCT semester
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/

-- =========================================================
-- END OF 04_registrar_pkg.sql
-- =========================================================
