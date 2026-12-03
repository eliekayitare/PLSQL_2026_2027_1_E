SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE('G1 - Rows updated: ' || v_count);
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;

    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, '    jane ', ' DOE', 'Jane.Doe@Email.com');

    DBMS_OUTPUT.PUT_LINE('G2 - PASS');
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;

    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, 'Jane', 'Doe', 'jane.doe-at-email');

    DBMS_OUTPUT.PUT_LINE('G3 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1010, 103);

    DBMS_OUTPUT.PUT_LINE('G5 - PASS. Enrollment ID: ' || v_id);
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1016, 110);

    DBMS_OUTPUT.PUT_LINE('G6 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 - FAIL: ' || SQLERRM);
        END IF;
END;
/

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM enrollments
    WHERE student_id = 1049 AND status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('G7 - Dropped enrollments: ' || v_count);
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1049, 105);

    DBMS_OUTPUT.PUT_LINE('G8 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 - FAIL: ' || SQLERRM);
        END IF;
END;
/

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_id FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_id, 1020, 115);

    DBMS_OUTPUT.PUT_LINE('G10 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 - FAIL: ' || SQLERRM);
        END IF;
END;
/

UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    SELECT score, grade INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

    DBMS_OUTPUT.PUT_LINE('G12 - Score: ' || v_score || ', Grade: ' || v_grade);
END;
/

DECLARE
BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G13 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G14 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 - FAIL: ' || SQLERRM);
        END IF;
END;
/

DECLARE
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    DELETE FROM enrollments WHERE enrollment_id = 75;

    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('G16 - FAIL');
EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);

        IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE('G16 - PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G16 - FAIL: ' || SQLERRM);
        END IF;
END;
/

SELECT action, COUNT(*) AS total
FROM enrollment_audit
GROUP BY action
ORDER BY action;

SELECT COUNT(*) AS total_audit_records
FROM enrollment_audit;

BEGIN
    report_pkg.audit_report;
END;
/

ROLLBACK;

SELECT COUNT(*) AS total_enrollments FROM enrollments;
SELECT COUNT(*) AS total_students FROM students;

SELECT max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS total_audit_records
FROM enrollment_audit;
