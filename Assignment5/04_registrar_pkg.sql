-- ============================================================
-- PACKAGE : registrar_pkg
-- Purpose : Enrollment, scores, GPA and session management (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : [SHEMA CEDRIC] ID : [29545]
-- ============================================================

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

END;
/
-- ============================================================
-- PACKAGE BODY : registrar_pkg
-- Purpose : Implements Registrar Module business operations.
-- ============================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    v_students_enrolled  NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved      NUMBER := 0;
    v_scores_rejected   NUMBER := 0;
    v_gpas_updated      NUMBER := 0;
    v_session_start TIMESTAMP;
    v_current_semester COURSES.semester%TYPE;


    -- ========================================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose: Checks whether a student can enroll.
    -- Parameters:
    --   p_student_id - student's ID.
    --   p_course_id  - course's ID.
    -- Returns: OK or the first failing business rule.
    -- Rules: R1, R2, R3, R4.
    -- ========================================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status STUDENTS.status%TYPE;
        v_gpa STUDENTS.gpa%TYPE;
        v_course_code COURSES.course_code%TYPE;
        v_seats NUMBER;
        v_count NUMBER;

    BEGIN

        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM STUDENTS
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status IS NULL
           OR v_status <> reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM COURSES
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;


        SELECT COUNT(*)
        INTO v_count
        FROM ENROLLMENTS
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_LIKE(v_course_code, '^CS5[0-9]{2}$') THEN

            IF v_gpa IS NULL
               OR v_gpa < reg_constants_pkg.c_500_min_gpa THEN

                RETURN 'GPA TOO LOW';

            END IF;

        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ========================================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose: Records an operation in REGISTRAR_LOG.
    -- Parameters:
    --   p_action     - action name.
    --   p_student_id - student involved.
    --   p_course_id  - course involved.
    --   p_details    - operation description.
    -- Rule: R8.
    -- ========================================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    )
    IS
    BEGIN

        INSERT INTO REGISTRAR_LOG (
            log_id,
            action,
            student_id,
            course_id,
            details
        )
        VALUES (
            REGISTRAR_LOG_SEQ.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details
        );

    END log_action;


    -- ========================================================
    -- PUBLIC PROCEDURE: enroll_student (VERSION 1)
    -- Purpose: Enroll student using course ID.
    -- Parameters:
    --   p_student_id - student's ID.
    --   p_course_id  - course ID.
    --   p_message    - result message.
    -- Rules: R1, R2, R3, R4, R8, R9.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code COURSES.course_code%TYPE;

    BEGIN

        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN

            v_enrollments_rejected := v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            p_message := 'Rejected: ' || v_result;

            RETURN;

        END IF;

        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM COURSES
        WHERE course_id = p_course_id;

        
        INSERT INTO ENROLLMENTS (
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


        v_students_enrolled := v_students_enrolled + 1;

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            'Student enrolled in ' || v_course_code
        );


        p_message :=
            'Enrolled: ' || v_student_name ||
            ' in ' || v_course_code ||
            ' (' || v_current_semester || ')';

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: enroll_student (VERSION 2)
    -- Purpose: Enroll student using course code.
    -- Parameters:
    --   p_student_id  - student's ID.
    --   p_course_code - course code.
    --   p_message     - result message.
    -- Rules: R1, R2, R3, R4, R8, R9.
    -- ========================================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id COURSES.course_id%TYPE;

    BEGIN

        BEGIN

            SELECT course_id
            INTO v_course_id
            FROM COURSES
            WHERE course_code = p_course_code;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                p_message := 'Rejected: COURSE NOT FOUND';

                RETURN;

        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ========================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose: Validate, round and save a student's score.
    -- Parameters:
    --   p_enrollment_id - enrollment ID.
    --   p_score         - original score.
    --   p_message       - result message.
    -- Rules: R5, R6, R8, R9.
    -- ========================================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.student_id%TYPE;
        v_course_id ENROLLMENTS.course_id%TYPE;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(1);

    BEGIN

        BEGIN

            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM ENROLLMENTS
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'ENROLLMENT NOT FOUND: ' || p_enrollment_id
                );

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                RETURN;

        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'INVALID SCORE'
            );

            p_message := 'Rejected: INVALID SCORE';

            RETURN;

        END IF;

        v_rounded_score := reg_util_pkg.round_score(p_score);

        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE ENROLLMENTS
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;


        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Score saved: ' || v_rounded_score ||
            ' (' || v_grade || ')'
        );

        p_message :=
            'Score saved: ' || v_rounded_score ||
            ' (' || v_grade || ')';

    END record_score;


    -- ========================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose: Calculate and update student's GPA.
    -- Parameters:
    --   p_student_id - student's ID.
    --   p_old_gpa    - GPA before calculation.
    --   p_new_gpa    - GPA after calculation.
    -- Rule: R7, R8, R9.
    -- ========================================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_graded_count NUMBER;
        v_average NUMBER;

    BEGIN

        SELECT gpa
        INTO p_old_gpa
        FROM STUDENTS
        WHERE student_id = p_student_id;

        p_new_gpa := p_old_gpa;

        SELECT COUNT(score), AVG(score)
        INTO v_graded_count, v_average
        FROM ENROLLMENTS
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_graded_count = 0 THEN
            RETURN;
        END IF;

        p_new_gpa := LEAST(
            reg_constants_pkg.c_gpa_max,
            ROUND(
                v_average / reg_constants_pkg.c_gpa_divisor,
                2
            )
        );

        IF p_old_gpa IS NULL OR p_old_gpa <> p_new_gpa THEN

            UPDATE STUDENTS
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;


            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );


            v_gpas_updated := v_gpas_updated + 1;

        END IF;

    END recalculate_gpa;


    -- ========================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose: Displays all operations in the current session.
    -- Parameters: None.
    -- ========================================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Semester: ' || v_current_semester
        );

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_students_enrolled
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_enrollments_rejected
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
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose: Resets session counters to zero.
    -- Parameters: None.
    -- ========================================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset successfully.');

    END reset_session;


    -- ========================================================
    -- PACKAGE INITIALIZATION SECTION
    -- Purpose: Runs once when package is first loaded
    --          into a database session.
    -- ========================================================

BEGIN

    v_session_start := SYSTIMESTAMP;

    BEGIN

        SELECT semester
        INTO v_current_semester
        FROM COURSES
        WHERE semester IS NOT NULL
          AND ROWNUM = 1;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_current_semester := 'Unknown semester';
    END;


    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/


-- ============================================================
-- TEST : REGISTRAR_PKG
-- Purpose: Test enrollment, score, GPA and session management.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    v_student_id NUMBER;
    v_course_id NUMBER;
    v_enrollment_id NUMBER;

BEGIN

    SELECT student_id
    INTO v_student_id
    FROM STUDENTS
    WHERE status = reg_constants_pkg.c_status_active
      AND ROWNUM = 1;

    SELECT c.course_id
    INTO v_course_id
    FROM COURSES c
    WHERE reg_util_pkg.seats_left(c.course_id) > 0
      AND ROWNUM = 1;


    DBMS_OUTPUT.PUT_LINE('TEST 1: ENROLLMENT');

    registrar_pkg.enroll_student(
        v_student_id,
        v_course_id,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('TEST 2: DUPLICATE ENROLLMENT');

    registrar_pkg.enroll_student(
        v_student_id,
        v_course_id,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE student_id = v_student_id
      AND course_id = v_course_id;


    DBMS_OUTPUT.PUT_LINE('TEST 3: RECORD SCORE');

    registrar_pkg.record_score(
        v_enrollment_id,
        87.7,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('TEST 4: INVALID SCORE');

    registrar_pkg.record_score(
        v_enrollment_id,
        120,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('TEST 5: RECALCULATE GPA');

    registrar_pkg.recalculate_gpa(
        v_student_id,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || NVL(TO_CHAR(v_old_gpa), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    DBMS_OUTPUT.PUT_LINE('TEST 6: SESSION SUMMARY');

    registrar_pkg.print_session_summary;


    ROLLBACK;

END;
/
-- ============================================================
-- END OF PHASE 3
-- ============================================================