
-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : Registrar management package
-- Contains: Student enrollment, score recording,
--           GPA recalculation and session reports
-- Author  : [IRADUKUNDA Pacifique] | ID: [29752]
-- ===========================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enroll a student using course ID
    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    -- Enroll a student using course code
    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Record or update a student's score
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

    -- Display registrar session activity
    PROCEDURE print_session_summary;

    -- Reset registrar session counters
    PROCEDURE reset_session;

END registrar_pkg;
/



-- ===========================================
-- PACKAGE BODY : registrar_pkg
-- Purpose      : Implements registrar operations
-- Author       : [IRADUKUNDA Pacifique] | ID: [29752]
-- ===========================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    ------------------------------------------------
    -- 1. PRIVATE SESSION VARIABLES
    ------------------------------------------------

    g_enrolled_count        NUMBER := 0;
    g_rejected_count        NUMBER := 0;
    g_scores_saved_count    NUMBER := 0;
    g_scores_rejected_count NUMBER := 0;
    g_gpa_updated_count     NUMBER := 0;

    g_session_start TIMESTAMP;
    g_current_semester VARCHAR2(20);

    ------------------------------------------------
    -- 2. PRIVATE PROCEDURE: log_action
    ------------------------------------------------

    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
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
            p_details,
            USER,
            SYSDATE
        );
    END log_action;


    ------------------------------------------------
    -- 3. PRIVATE FUNCTION: can_enroll
    ------------------------------------------------

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS

        v_status      VARCHAR2(20);
        v_gpa         NUMBER;
        v_course_code VARCHAR2(10);
        v_seats       NUMBER;
        v_count       NUMBER;

    BEGIN
        -- Rule 1: Student must exist
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Rule 2: Student must be Active
        IF v_status IS NULL
           OR UPPER(TRIM(v_status)) <> 'ACTIVE' THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Rule 3: Course must exist
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Rule 4: No duplicate active enrollment
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND UPPER(TRIM(status)) = 'ACTIVE';

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- Rule 5: Course must have available seats
        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Rule 6: 500-level courses require GPA >= 3.0
        IF REGEXP_LIKE(
               UPPER(TRIM(v_course_code)),
               '(^|[^0-9])5[0-9][0-9]'
           )
           AND NVL(v_gpa, 0) <
               reg_constants_pkg.c_gpa_500_min THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    ------------------------------------------------
    -- 4. PUBLIC PROCEDURE: enroll_student
    -- Version 1: Course ID
    ------------------------------------------------

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    ) IS

        v_result VARCHAR2(100);

    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN

            g_rejected_count := g_rejected_count + 1;

            p_message := v_result;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            RETURN;
        END IF;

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

        g_enrolled_count := g_enrolled_count + 1;

        p_message := 'ENROLLED';

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
        );

    END enroll_student;


    ------------------------------------------------
    -- 5. PUBLIC PROCEDURE: enroll_student
    -- Version 2: Course Code
    ------------------------------------------------

    PROCEDURE enroll_student(
        p_student_id  IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS

        v_course_id NUMBER;

    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(TRIM(course_code)) =
                  UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_rejected_count := g_rejected_count + 1;

                p_message := 'COURSE NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'Course code not found: ' || p_course_code
                );

                RETURN;
        END;

        -- Call the course ID version
        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    ------------------------------------------------
    -- 6. PUBLIC PROCEDURE: record_score
    ------------------------------------------------

    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    ) IS

        v_student_id NUMBER;
        v_course_id  NUMBER;
        v_old_score  NUMBER;
        v_new_score  NUMBER;
        v_new_grade  VARCHAR2(2);

    BEGIN
        BEGIN
            SELECT student_id, course_id, score
            INTO v_student_id, v_course_id, v_old_score
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                g_scores_rejected_count :=
                    g_scores_rejected_count + 1;

                p_message := 'ENROLLMENT NOT FOUND';

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                RETURN;
        END;

        -- Validate score range
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            g_scores_rejected_count :=
                g_scores_rejected_count + 1;

            p_message := 'INVALID SCORE';

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                'Rejected score: ' ||
                NVL(TO_CHAR(p_score), 'NULL')
            );

            RETURN;
        END IF;

        -- Round score to nearest 0.5
        v_new_score := reg_util_pkg.round_score(p_score);

        -- Calculate letter grade
        v_new_grade := reg_util_pkg.letter_grade(v_new_score);

        -- Update enrollment
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE enrollment_id = p_enrollment_id;

        g_scores_saved_count := g_scores_saved_count + 1;

        p_message := 'SCORE SAVED: ' || TO_CHAR(v_new_score);

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            'Old score: ' ||
            NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_new_score) ||
            ', Grade: ' || v_new_grade
        );

    END record_score;


    ------------------------------------------------
    -- 7. PUBLIC PROCEDURE: recalculate_gpa
    ------------------------------------------------

    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS

        v_average_score NUMBER;

    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        p_new_gpa := p_old_gpa;

        SELECT AVG(score)
        INTO v_average_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Do not update when there are no graded courses
        IF v_average_score IS NULL THEN
            RETURN;
        END IF;

        p_new_gpa := LEAST(
            ROUND(
                v_average_score /
                reg_constants_pkg.c_gpa_divisor,
                2
            ),
            reg_constants_pkg.c_gpa_max
        );

        IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            g_gpa_updated_count := g_gpa_updated_count + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'Old GPA: ' ||
                NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

        END IF;

    END recalculate_gpa;


    ------------------------------------------------
    -- 8. PUBLIC PROCEDURE: print_session_summary
    ------------------------------------------------

    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE(
            'Current semester: ' || g_current_semester
        );

        DBMS_OUTPUT.PUT_LINE(
            'Session started: ' ||
            TO_CHAR(g_session_start, 'DD-MON-YYYY HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Successful enrollments: ' || g_enrolled_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected enrollments: ' || g_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores saved: ' || g_scores_saved_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Scores rejected: ' || g_scores_rejected_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPAs updated: ' || g_gpa_updated_count
        );

        DBMS_OUTPUT.PUT_LINE('================================');

    END print_session_summary;


    ------------------------------------------------
    -- 9. PUBLIC PROCEDURE: reset_session
    ------------------------------------------------

    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_count := 0;
        g_rejected_count := 0;
        g_scores_saved_count := 0;
        g_scores_rejected_count := 0;
        g_gpa_updated_count := 0;

        g_session_start := SYSTIMESTAMP;

        DBMS_OUTPUT.PUT_LINE(
            'Registrar session counters have been reset.'
        );

    END reset_session;


    ------------------------------------------------
    -- 10. PACKAGE INITIALIZATION
    ------------------------------------------------

BEGIN
    g_session_start := SYSTIMESTAMP;

    SELECT MAX(semester)
    INTO g_current_semester
    FROM courses;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || g_current_semester
    );

END registrar_pkg;
/

--show that both the package and package body works
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

