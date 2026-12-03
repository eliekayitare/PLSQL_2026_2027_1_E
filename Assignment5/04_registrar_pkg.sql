================================================
--PACKAGE: registar_pkg
--PURPOSE: Handles core registrar operartions.
--AUTHOR: CYUSA Salim  ID: 29677
================================================
CREATE OR REPLACE PACKAGE registrar_pkg IS
    -- Session counters
    g_enroll_success NUMBER := 0;
    g_enroll_failed  NUMBER := 0;
    g_score_updates  NUMBER := 0;
    -------------------------------------------------
    -- Enrollment Procedures (Overloaded)
    -------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id NUMBER,
        p_course_id  NUMBER
    );
    PROCEDURE enroll_student(
        p_student_email VARCHAR2,
        p_course_code   VARCHAR2
    );
    -------------------------------------------------
    -- Score Procedure
    -------------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id NUMBER,
        p_score NUMBER
    );
    -------------------------------------------------
    -- GPA
    -------------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id NUMBER
    );
    -------------------------------------------------
    -- Session Management
    -------------------------------------------------
    PROCEDURE print_session_summary;
    PROCEDURE reset_session;
END registrar_pkg;
/

--Package body
CREATE OR REPLACE PACKAGE BODY registrar_pkg IS
    -------------------------------------------------
    -- PRIVATE FUNCTION
    -------------------------------------------------
    FUNCTION can_enroll(
        p_student_id NUMBER,
        p_course_id NUMBER
    )
    RETURN BOOLEAN
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
        AND course_id = p_course_id;
        RETURN v_count = 0;
    EXCEPTION
        WHEN OTHERS THEN
            RETURN FALSE;
    END can_enroll;
    -------------------------------------------------
    -- PRIVATE LOG PROCEDURE
    -------------------------------------------------
    PROCEDURE log_action(
        p_action VARCHAR2,
        p_details VARCHAR2
    )
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '[' || p_action || '] ' || p_details
        );
    END log_action;
    -------------------------------------------------
    -- ENROLL BY IDS
    -------------------------------------------------
    PROCEDURE enroll_student(
        p_student_id NUMBER,
        p_course_id NUMBER
    )
    IS
    BEGIN
        IF can_enroll(
                p_student_id,
                p_course_id
           ) THEN
            INSERT INTO enrollments(
                enrollment_id,
                student_id,
                course_id,
                enrollment_date
            )
            VALUES(
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE
            );
            g_enroll_success :=
                g_enroll_success + 1;
            log_action(
                'ENROLL',
                'Student enrolled successfully'
            );
        ELSE
            g_enroll_failed :=
                g_enroll_failed + 1;
            log_action(
                'ENROLL_FAILED',
                'Duplicate enrollment rejected'
            );
        END IF;
    END enroll_student;
    -------------------------------------------------
    -- ENROLL BY EMAIL + COURSE CODE
    -------------------------------------------------
    PROCEDURE enroll_student(
        p_student_email VARCHAR2,
        p_course_code VARCHAR2
    )
    IS
        v_student_id NUMBER;
        v_course_id NUMBER;
    BEGIN
        SELECT student_id
        INTO v_student_id
        FROM students
        WHERE email = p_student_email;
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;
        enroll_student(
            v_student_id,
            v_course_id
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            g_enroll_failed :=
                g_enroll_failed + 1;
            log_action(
                'ENROLL_FAILED',
                'Student or Course not found'
            );
    END enroll_student;
    -------------------------------------------------
    -- RECORD SCORE
    -------------------------------------------------
    PROCEDURE record_score(
        p_enrollment_id NUMBER,
        p_score NUMBER
    )
    IS
    BEGIN
        UPDATE enrollments
        SET score = p_score
        WHERE enrollment_id =
              p_enrollment_id;
        g_score_updates :=
            g_score_updates + 1;
        log_action(
            'SCORE',
            'Score updated'
        );
    END record_score;
    -------------------------------------------------
    -- GPA
    -------------------------------------------------
    PROCEDURE recalculate_gpa(
        p_student_id NUMBER
    )
    IS
        v_avg_score NUMBER;
        v_gpa NUMBER;
    BEGIN
        SELECT AVG(score)
        INTO v_avg_score
        FROM enrollments
        WHERE student_id =
              p_student_id;
        v_gpa :=
            ROUND(v_avg_score / 25,2);
        UPDATE students
        SET gpa = v_gpa
        WHERE student_id =
              p_student_id;
        log_action(
            'GPA_UPDATE',
            'GPA recalculated'
        );
    END recalculate_gpa;
    -------------------------------------------------
    -- SUMMARY
    -------------------------------------------------
    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            'Successful Enrollments: '
             || g_enroll_success
        );
        DBMS_OUTPUT.PUT_LINE(
            'Failed Enrollments: '
             || g_enroll_failed
        );
        DBMS_OUTPUT.PUT_LINE(
            'Score Updates: '
             || g_score_updates
        );
    END print_session_summary;
    -------------------------------------------------
    -- RESET
    -------------------------------------------------
    PROCEDURE reset_session
    IS
    BEGIN
        g_enroll_success := 0;
        g_enroll_failed := 0;
        g_score_updates := 0;
    END reset_session;
BEGIN
    g_enroll_success := 0;
    g_enroll_failed := 0;
    g_score_updates := 0;
END registrar_pkg;
/

