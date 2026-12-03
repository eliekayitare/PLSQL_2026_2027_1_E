SET SERVEROUTPUT ON;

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

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    v_session_start TIMESTAMP := SYSTIMESTAMP;
    v_current_semester VARCHAR2(100);

    v_students_enrolled NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved NUMBER := 0;
    v_scores_rejected NUMBER := 0;
    v_gpas_updated NUMBER := 0;

    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    )
    RETURN VARCHAR2
    IS
        v_status students.status%TYPE;
        v_gpa students.gpa%TYPE;
        v_course_code courses.course_code%TYPE;
        v_count NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa
            INTO v_status, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        IF v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_LIKE(v_course_code, '[0-9]+$')
           AND TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+$')) >= 500
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_500_min
        THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


    PROCEDURE log_action(
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO registrar_log(
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        )
        VALUES(
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );
    END log_action;


    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_result VARCHAR2(100);
        v_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
        v_semester courses.semester%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN
            p_message := 'Rejected: ' || v_result;

            v_enrollments_rejected := v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                v_result
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        SELECT course_code, semester
        INTO v_course_code, v_semester
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments(
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES(
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            reg_constants_pkg.c_enrollment_active
        );

        v_name := reg_util_pkg.student_name(p_student_id);

        p_message := 'Enrolled: ' || v_name ||
                     ' in ' || v_course_code ||
                     ' (' || v_semester || ')';

        v_students_enrolled := v_students_enrolled + 1;

        log_action(
            reg_constants_pkg.c_log_enroll,
            p_student_id,
            p_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END enroll_student;


    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';

                v_enrollments_rejected := v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    'COURSE NOT FOUND: ' || p_course_code
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        enroll_student(
            p_student_id,
            v_course_id,
            p_message
        );

    END enroll_student;


    PROCEDURE record_score(
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id enrollments.student_id%TYPE;
        v_course_id enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max
        THEN
            p_message := 'Rejected: SCORE OUT OF RANGE';

            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                NULL,
                NULL,
                'Enrollment ' || p_enrollment_id ||
                ', invalid score ' || NVL(TO_CHAR(p_score), 'NULL')
            );

            DBMS_OUTPUT.PUT_LINE(p_message);
            RETURN;
        END IF;

        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';

                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_score_rejected,
                    NULL,
                    NULL,
                    'Enrollment not found: ' || p_enrollment_id
                );

                DBMS_OUTPUT.PUT_LINE(p_message);
                RETURN;
        END;

        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || v_rounded_score ||
                     ' (' || v_grade || ')';

        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

        DBMS_OUTPUT.PUT_LINE(p_message);

    END record_score;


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

        SELECT COUNT(score), AVG(score)
        INTO v_count, v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        p_new_gpa := p_old_gpa;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'No graded enrollments for student ' || p_student_id
            );
            RETURN;
        END IF;

        p_new_gpa := LEAST(
            reg_constants_pkg.c_gpa_max,
            ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2)
        );

        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            v_gpas_updated := v_gpas_updated + 1;

            log_action(
                reg_constants_pkg.c_log_gpa_update,
                p_student_id,
                NULL,
                'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ' to ' || TO_CHAR(p_new_gpa)
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ' -> ' || TO_CHAR(p_new_gpa)
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;

            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
    END recalculate_gpa;


    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session started: ' || TO_CHAR(v_session_start));
        DBMS_OUTPUT.PUT_LINE('Semester: ' || NVL(v_current_semester, 'Unknown'));
        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_students_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_enrollments_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);
        DBMS_OUTPUT.PUT_LINE('================================');
    END print_session_summary;


    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        v_session_start := SYSTIMESTAMP;

        DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');
    END reset_session;


BEGIN
    SELECT semester
    INTO v_current_semester
    FROM courses
    WHERE ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' ||
        NVL(v_current_semester, 'Unknown semester')
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        v_current_semester := 'Unknown';
        DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for Unknown semester');

END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg;
SHOW ERRORS PACKAGE BODY registrar_pkg;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;