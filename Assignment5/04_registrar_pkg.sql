
-- ============================================
-- ASSIGNMENT 5: PHASE 3
-- Package: registrar_pkg
-- Purpose: Private routines, public procedures,
--          session state and initialization
-- Author: MANZI KEVIN | ID: 28242
-- ============================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enroll student using course ID
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Enroll student using course code
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    -- Record student score
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Recalculate student GPA
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Display session summary
    PROCEDURE print_session_summary;

    -- Reset session counters
    PROCEDURE reset_session;

END registrar_pkg;
/

-- ============================================
-- PACKAGE BODY
-- ============================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ========================================
    -- PRIVATE SESSION COUNTERS
    -- ========================================

    v_students_enrolled    NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved         NUMBER := 0;
    v_scores_rejected      NUMBER := 0;
    v_gpas_updated         NUMBER := 0;

    -- ========================================
    -- PRIVATE SESSION VARIABLES
    -- ========================================

    v_session_start    TIMESTAMP;
    v_current_semester COURSES.SEMESTER%TYPE;

    -- ========================================
    -- PRIVATE FUNCTION: CAN_ENROLL
    -- ========================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    )
    RETURN VARCHAR2
    IS
        v_student_count     NUMBER;
        v_course_count      NUMBER;
        v_student_status    STUDENTS.STATUS%TYPE;
        v_student_gpa       STUDENTS.GPA%TYPE;
        v_course_code       COURSES.COURSE_CODE%TYPE;
        v_enrollment_count  NUMBER;
        v_seats             NUMBER;
    BEGIN

        -- 1. Check whether student exists
        SELECT COUNT(*)
        INTO v_student_count
        FROM students
        WHERE student_id = p_student_id;

        IF v_student_count = 0 THEN
            RETURN 'STUDENT NOT FOUND';
        END IF;

        -- 2. Check whether student is active
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        IF UPPER(TRIM(v_student_status)) <>
           UPPER(TRIM(reg_constants_pkg.c_student_active)) THEN
             RETURN 'STUDENT NOT ACTIVE';
        END IF;
        -- 3. Check whether course exists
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

        -- 4. Check whether student is already enrolled
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_enrollment_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. Check available seats
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. Check GPA requirement for 500-level courses
        IF SUBSTR(
               REGEXP_SUBSTR(v_course_code, '[0-9]+'),
               1,
               1
           ) = '5'
           AND NVL(v_student_gpa, 0)
               < reg_constants_pkg.c_gpa_500_min
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ========================================
    -- PRIVATE PROCEDURE: LOG_ACTION
    -- ========================================

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER DEFAULT NULL,
        p_details    IN VARCHAR2 DEFAULT NULL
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


    -- ========================================
    -- PUBLIC PROCEDURE: ENROLL USING COURSE ID
    -- ========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result       VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code  COURSES.COURSE_CODE%TYPE;
    BEGIN

        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result = 'OK' THEN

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

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Enrollment successful'
            );

            v_students_enrolled := v_students_enrolled + 1;

            p_message := 'Enrolled: ' || v_student_name ||
                         ' in ' || v_course_code ||
                         ' (' || v_current_semester || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            v_enrollments_rejected :=
                v_enrollments_rejected + 1;

            p_message := 'Rejected: ' || v_result;

        END IF;

    END enroll_student;


    -- ========================================
    -- PUBLIC PROCEDURE: ENROLL USING COURSE CODE
    -- ========================================

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    )
    IS
        v_course_id NUMBER;
    BEGIN

        -- Find course ID using course code
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND'
                );

                v_enrollments_rejected :=
                    v_enrollments_rejected + 1;

                p_message := 'Rejected: COURSE NOT FOUND';

                RETURN;
        END;

        -- Reuse the course-ID version
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ========================================
    -- PUBLIC PROCEDURE: RECORD SCORE
    -- ========================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id NUMBER;
        v_course_id  NUMBER;
        v_old_score  NUMBER;
        v_new_score  NUMBER;
    BEGIN

        -- Check score limits first
        IF p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL,
                NULL,
                'Invalid score: ' || p_score ||
                ', Enrollment ID: ' || p_enrollment_id
            );

            v_scores_rejected := v_scores_rejected + 1;

            p_message :=
                'Rejected: Score must be between 0 and 100';

            RETURN;
        END IF;

        -- Find the enrollment
        BEGIN

            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                v_scores_rejected := v_scores_rejected + 1;

                p_message := 'Rejected: Enrollment not found';

                RETURN;
        END;

        -- Round score using utility package
        v_new_score := reg_util_pkg.round_score(p_score);

        -- Update score and letter grade
        UPDATE enrollments
        SET score = v_new_score,
            grade = reg_util_pkg.letter_grade(v_new_score)
        WHERE enrollment_id = p_enrollment_id;

        -- Record successful score action
        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || v_new_score
        );

        v_scores_saved := v_scores_saved + 1;

        p_message := 'Score saved: ' || v_new_score ||
                     ' (' ||
                     reg_util_pkg.letter_grade(v_new_score) ||
                     ')';

    END record_score;


    -- ========================================
    -- PUBLIC PROCEDURE: RECALCULATE GPA
    -- ========================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average NUMBER;
    BEGIN

        -- Get current GPA
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        -- Calculate average from graded enrollments
        SELECT ROUND(AVG(score), 2)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Convert average score to GPA
        p_new_gpa := LEAST(
            ROUND(
                v_average / reg_constants_pkg.c_gpa_divisor,
                2
            ),
            reg_constants_pkg.c_gpa_max
        );

        -- Update only when GPA has changed
        IF p_new_gpa IS NOT NULL
           AND NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1)
        THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' || p_old_gpa ||
                ', New GPA: ' || p_new_gpa
            );

            v_gpas_updated := v_gpas_updated + 1;

        ELSE

            p_new_gpa := p_old_gpa;

        END IF;

    END recalculate_gpa;


    -- ========================================
    -- PUBLIC PROCEDURE: PRINT SESSION SUMMARY
    -- ========================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(
                v_session_start,
                'DD-MON-YYYY HH24:MI:SS'
            )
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

        DBMS_OUTPUT.PUT_LINE('================================');

    END print_session_summary;


    -- ========================================
    -- PUBLIC PROCEDURE: RESET SESSION
    -- ========================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters reset.'
        );

    END reset_session;


    -- ========================================
    -- PACKAGE INITIALIZATION SECTION
    -- ========================================

BEGIN

    -- Record when the package is initialized
    v_session_start := SYSTIMESTAMP;

    -- Read the current semester from COURSES
    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    -- Display initialization message
    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/
