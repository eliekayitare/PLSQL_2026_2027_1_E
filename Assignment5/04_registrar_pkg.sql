CREATE OR REPLACE PACKAGE registrar_pkg IS

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    );

    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message    OUT VARCHAR2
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

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

    v_students_enrolled  NUMBER := 0;
    v_enroll_rejected    NUMBER := 0;
    v_scores_saved       NUMBER := 0;
    v_scores_rejected    NUMBER := 0;
    v_gpas_updated       NUMBER := 0;

    v_session_start TIMESTAMP;
    v_current_semester courses.semester%TYPE;


    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status       students.status%TYPE;
        v_gpa          students.gpa%TYPE;
        v_course_code  courses.course_code%TYPE;
        v_seats        NUMBER;
        v_count        NUMBER;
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

        IF v_status <> reg_constants_pkg.c_active_status THEN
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

        v_seats := reg_util_pkg.seats_left(p_course_id);

        IF v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        IF REGEXP_LIKE(v_course_code, '^[A-Z]+5') 
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_500_min THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;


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


    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_message    OUT VARCHAR2
    )
    IS
        v_result       VARCHAR2(100);
        v_name         VARCHAR2(200);
        v_course_code  courses.course_code%TYPE;
        v_semester     courses.semester%TYPE;
    BEGIN
        v_result := can_enroll(p_student_id, p_course_id);

        IF v_result <> 'OK' THEN
            p_message := 'Rejected: ' || v_result;

            v_enroll_rejected := v_enroll_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            RETURN;
        END IF;

        SELECT course_code, semester
        INTO v_course_code, v_semester
        FROM courses
        WHERE course_id = p_course_id;

        v_name := reg_util_pkg.student_name(p_student_id);

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            (SELECT NVL(MAX(enrollment_id), 0) + 1
             FROM enrollments),
            p_student_id,
            p_course_id,
            SYSDATE,
            reg_constants_pkg.c_active_status
        );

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

    EXCEPTION
        WHEN OTHERS THEN
            p_message := 'Rejected: ' || SQLERRM;
            v_enroll_rejected := v_enroll_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );
    END enroll_student;


    PROCEDURE enroll_student(
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message    OUT VARCHAR2
    )
    IS
        v_course_id NUMBER;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(course_code) = UPPER(p_course_code);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';
                v_enroll_rejected := v_enroll_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    p_message
                );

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
        p_score         IN NUMBER,
        p_message       OUT VARCHAR2
    )
    IS
        v_student_id NUMBER;
        v_course_id  NUMBER;
        v_rounded    NUMBER;
        v_grade      VARCHAR2(2);
    BEGIN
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
                    p_message
                );

                RETURN;
        END;

        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            p_message := 'Rejected: SCORE MUST BE BETWEEN 0 AND 100';
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            RETURN;
        END IF;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        UPDATE enrollments
        SET score = v_rounded,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' ||
                     TO_CHAR(v_rounded) ||
                     ' (' || v_grade || ')';

        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );
    END record_score;


    PROCEDURE recalculate_gpa(
        p_student_id IN NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    )
    IS
        v_average NUMBER;
    BEGIN
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT AVG(score)
        INTO v_average
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        IF v_average IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(
            ROUND(
                v_average / reg_constants_pkg.c_gpa_divisor,
                2
            ),
            reg_constants_pkg.c_gpa_max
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
                'GPA changed from ' || p_old_gpa ||
                ' to ' || p_new_gpa
            );
        END IF;
    END recalculate_gpa;


    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Session started: ' ||
            TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS'));

        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_students_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_enroll_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);
    END print_session_summary;


    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enroll_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session;


    BEGIN
        v_session_start := SYSTIMESTAMP;

        BEGIN
            SELECT semester
            INTO v_current_semester
            FROM courses
            WHERE ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_current_semester := 'Not available';
        END;

        DBMS_OUTPUT.PUT_LINE(
            'registrar_pkg loaded for ' || v_current_semester
        );

END registrar_pkg;
/

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY OBJECT_TYPE;

SELECT *
FROM USER_ERRORS
WHERE NAME = 'REGISTRAR_PKG'
ORDER BY SEQUENCE;
