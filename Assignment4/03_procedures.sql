CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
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
END;
/

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(30);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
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
            'Active'
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in ' || v_course_code
        );

        p_message := 'Enrolled: ' ||
                     fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;
    ELSE
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_old_score enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_new_score NUMBER;
    v_grade enrollments.grade%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Invalid score';
        RETURN;
    END IF;

    BEGIN
        SELECT score, student_id, course_id
        INTO v_old_score, v_student_id, v_course_id
        FROM enrollments
        WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;

    v_new_score := p_score;
    pr_round_score(v_new_score);
    v_grade := fn_letter_grade(v_new_score);

    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: Enrollment not found';
    ELSE
        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score = ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score = ' || TO_CHAR(v_new_score)
        );

        p_message := 'Score saved: ' || TO_CHAR(v_new_score) ||
                     ' (' || v_grade || ')';
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

    IF p_new_gpa <> p_old_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || p_old_gpa ||
            ', New GPA: ' || p_new_gpa
        );
    END IF;
END;
/



SET SERVEROUTPUT ON

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Original Score: ' || v_score);

    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded Score: ' || v_score);
END;
/




SET SERVEROUTPUT ON

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_enroll_student(1001, 101, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_enroll_student(1016, 110, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

ROLLBACK;




SET SERVEROUTPUT ON

DECLARE
    v_message VARCHAR2(400);
BEGIN
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

ROLLBACK;



SET SERVEROUTPUT ON

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/

ROLLBACK;



SET SERVEROUTPUT ON

BEGIN
    pr_course_report('Computer Science');
END;
/
