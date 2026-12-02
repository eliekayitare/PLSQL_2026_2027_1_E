SET SERVEROUTPUT ON;

BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    DBMS_OUTPUT.PUT_LINE('G1 PASS: rows updated = ' || SQL%ROWCOUNT);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
END;
/

DECLARE
    v_student_id NUMBER;
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_email students.email%TYPE;
    v_status students.status%TYPE;
BEGIN
    SELECT student_seq.NEXTVAL
    INTO v_student_id
    FROM dual;

    INSERT INTO students (
        student_id, first_name, last_name, email
    )
    VALUES (
        v_student_id, '   jane ', ' DOE', 'Jane.Doe@Email.com'
    );

    SELECT first_name, last_name, email, status
    INTO v_first_name, v_last_name, v_email, v_status
    FROM students
    WHERE student_id = v_student_id;

    DBMS_OUTPUT.PUT_LINE(
        'G2 PASS: ' || v_first_name || ' / ' ||
        v_last_name || ' / ' || v_email ||
        ' / ' || v_status
    );
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
END;
/

DECLARE
    v_student_id NUMBER;
BEGIN
    SELECT student_seq.NEXTVAL
    INTO v_student_id
    FROM dual;

    INSERT INTO students (
        student_id, first_name, last_name, email
    )
    VALUES (
        v_student_id, 'Jane', 'Doe', 'jane.doe-at-email'
    );

    DBMS_OUTPUT.PUT_LINE('G3 FAIL: invalid e-mail was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4 FAIL: invalid status was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

DECLARE
    v_enrollment_id NUMBER;
    v_enrollment_date enrollments.enrollment_date%TYPE;
    v_status enrollments.status%TYPE;
BEGIN
    SELECT enrollment_seq.NEXTVAL
    INTO v_enrollment_id
    FROM dual;

    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        v_enrollment_id, 1010, 103
    );

    DBMS_OUTPUT.PUT_LINE('G5 PASS: enrollment ID = ' || v_enrollment_id);

    SELECT enrollment_date, status
    INTO v_enrollment_date, v_status
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    DBMS_OUTPUT.PUT_LINE(
        'G5 defaults: ' || TO_CHAR(v_enrollment_date, 'YYYY-MM-DD') ||
        ' / ' || v_status
    );
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLCODE || ' ' || SQLERRM);
END;
/

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT enrollment_seq.NEXTVAL
    INTO v_enrollment_id
    FROM dual;

    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        v_enrollment_id, 1016, 110
    );

    DBMS_OUTPUT.PUT_LINE('G6 FAIL: low-GPA enrollment was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

DECLARE
    v_dropped_count NUMBER;
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    SELECT COUNT(*)
    INTO v_dropped_count
    FROM enrollments
    WHERE student_id = 1049
      AND status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('G7 PASS: student 1049 suspended');
    DBMS_OUTPUT.PUT_LINE('G7 dropped enrollments = ' || v_dropped_count);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLCODE || ' ' || SQLERRM);
END;
/

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT enrollment_seq.NEXTVAL
    INTO v_enrollment_id
    FROM dual;

    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        v_enrollment_id, 1049, 105
    );

    DBMS_OUTPUT.PUT_LINE('G8 FAIL: inactive student was enrolled');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G9 PASS: course 115 capacity set to 3');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLCODE || ' ' || SQLERRM);
END;
/

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT enrollment_seq.NEXTVAL
    INTO v_enrollment_id
    FROM dual;

    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        v_enrollment_id, 1020, 115
    );

    DBMS_OUTPUT.PUT_LINE('G10 FAIL: over-capacity enrollment was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11 FAIL: capacity below active enrollments was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE student_id = 1010
      AND course_id = 103
      AND enrollment_id = (
          SELECT MAX(enrollment_id)
          FROM enrollments
          WHERE student_id = 1010
            AND course_id = 103
      );

    DBMS_OUTPUT.PUT_LINE('G12 PASS: score update executed');
    FOR r IN (
        SELECT score, grade
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
          AND enrollment_id = (
              SELECT MAX(enrollment_id)
              FROM enrollments
              WHERE student_id = 1010
                AND course_id = 103
          )
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('G12 result: ' || r.score || ' / ' || r.grade);
    END LOOP;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLCODE || ' ' || SQLERRM);
END;
/

BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G13 FAIL: invalid score was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G14 FAIL: direct grade change was accepted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('G15 FAIL: course with enrollments was deleted');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLCODE || ' ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLCODE || ' ' || SQLERRM);
        END IF;
END;
/

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('G16 FAIL: delete succeeded in maintenance mode');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

SELECT action, COUNT(*) AS audit_count
FROM enrollment_audit
GROUP BY action
ORDER BY action;

BEGIN
    report_pkg.audit_report;
END;
/

ROLLBACK;

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS student_count
FROM students;

SELECT max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS audit_count
FROM enrollment_audit;

SELECT student_id, status
FROM students
WHERE student_id = 1049;
