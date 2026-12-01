SELECT sequence_name
FROM user_sequences
ORDER BY sequence_name; 

SELECT table_name, column_name, generation_type
FROM user_tab_identity_cols
WHERE table_name = 'ENROLLMENTS';

SELECT DISTINCT semester
FROM courses
ORDER BY semester;

SET SERVEROUTPUT ON;

-- ==================================================
-- PACKAGE : registrar_pkg
-- Purpose : Manage enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : [Your Name] | ID: [Your Student ID]
-- ==================================================


-- ==========================================
-- PACKAGE SPECIFICATION
-- ==========================================

CREATE OR REPLACE PACKAGE registrar_pkg IS

    -- Enroll using course ID
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Enroll using course code
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Record a student's score
    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Recalculate a student's GPA
    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Display current session summary
    PROCEDURE print_session_summary;

    -- Reset session counters
    PROCEDURE reset_session;

END registrar_pkg;
/

-- ==========================================
-- PACKAGE BODY
-- ==========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    -- Private session counters
    v_enrolled_count        NUMBER := 0;
    v_rejected_count        NUMBER := 0;
    v_scores_saved_count    NUMBER := 0;
    v_scores_rejected_count NUMBER := 0;
    v_gpas_updated_count    NUMBER := 0;

    -- Private session information
    v_session_start TIMESTAMP WITH TIME ZONE;
    v_current_semester courses.semester%TYPE;


    -- ==========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose : Check whether a student can enroll
    -- Parameters: student ID and course ID
    -- Returns : OK or the first failed rule
    -- Rules   : R1, R2, R3, R4
    -- ==========================================

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_student_status students.status%TYPE;
        v_student_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_number VARCHAR2(20);
        v_duplicate_count NUMBER;
        v_available_seats NUMBER;
    BEGIN

        -- Check 1: Student exists
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check 2: Student is active
        IF NVL(v_student_status, 'UNKNOWN') <>
           reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check 3: Course exists
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Check 4: No duplicate enrollment
        SELECT COUNT(*)
        INTO v_duplicate_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_duplicate_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Check 5: Course has available seats
        v_available_seats :=
            reg_util_pkg.seats_left(p_course_id);

        IF v_available_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check 6: 500-level course requires GPA >= 3.0
        v_course_number :=
            REGEXP_SUBSTR(v_course_code, '[0-9]+');

        IF SUBSTR(v_course_number, 1, 1) = '5'
           AND NVL(v_student_gpa, 0) <
               reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- ==========================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose : Record activities in REGISTRAR_LOG
    -- Parameters: action, student ID, course ID,
    --             details
    -- Rules   : R8
    -- ==========================================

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


    -- ==========================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Version 1: Uses course ID
    -- Purpose : Enroll an eligible student
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ==========================================

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(100);
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
    BEGIN

        v_result := can_enroll(
            p_student_id,
            p_course_id
        );

        IF v_result = 'OK' THEN

            v_student_name :=
                reg_util_pkg.student_name(p_student_id);

            SELECT course_code
            INTO v_course_code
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

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                'Student enrolled successfully'
            );

            v_enrolled_count := v_enrolled_count + 1;

            p_message :=
                'Enrolled: ' || v_student_name ||
                ' in ' || v_course_code ||
                ' (' || NVL(v_current_semester,
                            'Unknown semester') || ')';

        ELSE

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            v_rejected_count := v_rejected_count + 1;

            p_message := 'Rejected: ' || v_result;

        END IF;

    END enroll_student;


    -- ==========================================
    -- PUBLIC PROCEDURE: enroll_student
    -- Version 2: Uses course code
    -- Purpose : Find course ID, then enroll
    -- Rules   : R1, R2, R3, R4, R8, R9
    -- ==========================================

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
            WHERE UPPER(course_code) =
                  UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                v_rejected_count := v_rejected_count + 1;

                p_message := 'Rejected: COURSE NOT FOUND';

                RETURN;
        END;

        -- Call the course ID version
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    -- ==========================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Validate, round and record score
    -- Rules   : R5, R6, R8, R9
    -- ==========================================

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id enrollments.course_id%TYPE;
        v_old_score enrollments.score%TYPE;
        v_new_score NUMBER;
        v_grade enrollments.grade%TYPE;
    BEGIN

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
                    'Enrollment not found: ' ||
                    p_enrollment_id
                );

                v_scores_rejected_count :=
                    v_scores_rejected_count + 1;

                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                RETURN;
        END;

        -- Validate score range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score: ' ||
                NVL(TO_CHAR(p_score), 'NULL')
            );

            v_scores_rejected_count :=
                v_scores_rejected_count + 1;

            p_message :=
                'Rejected: SCORE MUST BE BETWEEN 0 AND 100';

            RETURN;
        END IF;

        -- Round score to nearest 0.5
        v_new_score :=
            reg_util_pkg.round_score(p_score);

        -- Calculate letter grade
        v_grade :=
            reg_util_pkg.letter_grade(v_new_score);

        -- Update enrollment
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT > 0 THEN

            log_action(
                reg_constants_pkg.c_log_score,
                v_student_id,
                v_course_id,
                'Old score: ' ||
                NVL(TO_CHAR(v_old_score), 'NULL') ||
                '; New score: ' || TO_CHAR(v_new_score) ||
                '; Grade: ' || v_grade
            );

            v_scores_saved_count :=
                v_scores_saved_count + 1;

            p_message :=
                'Score saved: ' || TO_CHAR(v_new_score) ||
                ' (' || v_grade || ')';

        ELSE

            p_message := 'Rejected: ENROLLMENT NOT FOUND';

        END IF;

    END record_score;


    -- ==========================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculate and update student GPA
    -- Rules   : R7, R8, R9
    -- ==========================================

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_graded_count NUMBER;
    BEGIN

        -- Get current GPA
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

        -- Count graded courses and calculate average
        SELECT COUNT(score), AVG(score)
        INTO v_graded_count, v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Do not change GPA if no course is graded
        IF v_graded_count = 0 THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        -- Calculate new GPA using rule R7
        p_new_gpa :=
            LEAST(
                ROUND(
                    v_average_score /
                    reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_gpa_max
            );

        -- Update only when GPA changes
        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                '; New GPA: ' || TO_CHAR(p_new_gpa)
            );

            v_gpas_updated_count :=
                v_gpas_updated_count + 1;

        END IF;

    END recalculate_gpa;


    -- ==========================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Display session activity counters
    -- ==========================================

    PROCEDURE print_session_summary
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Students enrolled: ' || v_enrolled_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollments rejected: ' || v_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || v_scores_saved_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || v_scores_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || v_gpas_updated_count
        );

        DBMS_OUTPUT.PUT_LINE('====================================');

    END print_session_summary;


    -- ==========================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Reset all session counters to zero
    -- ==========================================

    PROCEDURE reset_session
    IS
    BEGIN

        v_enrolled_count := 0;
        v_rejected_count := 0;
        v_scores_saved_count := 0;
        v_scores_rejected_count := 0;
        v_gpas_updated_count := 0;

        DBMS_OUTPUT.PUT_LINE(
            'Session counters have been reset.'
        );

    END reset_session;


    -- ==========================================
    -- PACKAGE INITIALIZATION SECTION
    -- ==========================================

BEGIN

    v_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO v_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

END registrar_pkg;
/


SELECT object_name || ' - ' ||
       object_type || ' - ' ||
       status AS package_check
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type = 'PACKAGE BODY';
  
  SELECT status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
  AND object_type = 'PACKAGE BODY';