
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 5.1: GO-LIVE INTEGRATION TEST
-- Student: Ishimwe Vanessa
-- Student ID: 27968
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- INITIAL DATABASE BASELINE
-- =====================================================

PROMPT =========================================
PROMPT INITIAL DATABASE COUNTS
PROMPT =========================================

SELECT COUNT(*) AS initial_students FROM students;

SELECT COUNT(*) AS initial_enrollments FROM enrollments;

SELECT max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS initial_audit_rows
FROM enrollment_audit;

-- =====================================================
-- G1: REPAIR EXISTING GRADES
-- =====================================================

PROMPT G1 - REPAIR EXISTING GRADES

DECLARE
    v_count NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'G1 updated rows: ' || v_count
    );

    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE score IS NOT NULL
      AND grade <>
          CASE
              WHEN score >= 90 THEN 'A'
              WHEN score >= 80 THEN 'B'
              WHEN score >= 70 THEN 'C'
              WHEN score >= 60 THEN 'D'
              ELSE 'F'
          END;

    DBMS_OUTPUT.PUT_LINE(
        'Remaining grade mismatches: ' || v_count
    );
END;
/

-- =====================================================
-- G2: STUDENT FORMATTING
-- =====================================================

PROMPT G2 - STUDENT FORMATTING

DECLARE
    v_student_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_student_id
    FROM students;

    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        v_student_id,
        '   jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS G2: Student inserted. ID: ' || v_student_id
    );

    FOR r IN (
        SELECT first_name, last_name, email, status
        FROM students
        WHERE student_id = v_student_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Name: ' || r.first_name || ' / ' || r.last_name
        );
        DBMS_OUTPUT.PUT_LINE('Email: ' || r.email);
        DBMS_OUTPUT.PUT_LINE('Status: ' || r.status);
    END LOOP;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL G2: ' || SQLERRM);
END;
/

-- =====================================================
-- G3: REJECT INVALID EMAIL
-- =====================================================

PROMPT G3 - INVALID EMAIL

DECLARE
    v_student_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_student_id
    FROM students;

    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_student_id,
            'Jane',
            'Invalid',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G3: Invalid email accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G3: Invalid email rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G3: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G4: REJECT INVALID STUDENT STATUS
-- =====================================================

PROMPT G4 - INVALID STUDENT STATUS

BEGIN
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G4: Invalid status accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G4: Invalid status rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G4: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G5: ENROLLMENT DEFAULT VALUES
-- =====================================================

PROMPT G5 - ENROLLMENT DEFAULT VALUES

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        v_enrollment_id,
        1010,
        103
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS G5: Enrollment inserted. ID: ' || v_enrollment_id
    );

    FOR r IN (
        SELECT enrollment_date, status
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Date: ' || TO_CHAR(r.enrollment_date, 'DD-MON-YYYY')
        );
        DBMS_OUTPUT.PUT_LINE('Status: ' || r.status);
    END LOOP;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL G5: ' || SQLERRM);
END;
/

-- =====================================================
-- G6: REJECT LOW GPA FOR 500-LEVEL COURSE
-- =====================================================

PROMPT G6 - LOW GPA

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G6: Low GPA enrollment accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G6: Low GPA enrollment rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G6: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G7: STUDENT STATUS CASCADE
-- =====================================================

PROMPT G7 - STATUS CASCADE

BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    DECLARE
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE(
            'Dropped enrollments found: ' || v_count
        );
    END;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL G7: ' || SQLERRM);
END;
/

-- =====================================================
-- G8: REJECT SUSPENDED STUDENT
-- =====================================================

PROMPT G8 - SUSPENDED STUDENT

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G8: Suspended student accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G8: Suspended student rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G8: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G9: UPDATE COURSE CAPACITY TO THREE
-- =====================================================

PROMPT G9 - COURSE CAPACITY

BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(
        'PASS G9: Course capacity updated to 3.'
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL G9: ' || SQLERRM);
END;
/

-- =====================================================
-- G10: REJECT ENROLLMENT WHEN COURSE IS FULL
-- =====================================================

PROMPT G10 - COURSE FULL

DECLARE
    v_enrollment_id NUMBER;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
    INTO v_enrollment_id
    FROM enrollments;

    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1020,
            115
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G10: Full course accepted enrollment.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G10: Full course rejected enrollment.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G10: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G11: REJECT CAPACITY BELOW ACTIVE ENROLLMENTS
-- =====================================================

PROMPT G11 - CAPACITY TOO LOW

BEGIN
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G11: Capacity reduction accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G11: Capacity reduction rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G11: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G12: SCORE ROUNDING AND AUTOMATIC GRADE
-- =====================================================

PROMPT G12 - SCORE ROUNDING

DECLARE
    v_enrollment_id NUMBER;
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    SELECT MAX(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = v_enrollment_id;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    DBMS_OUTPUT.PUT_LINE('Stored score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored grade: ' || v_grade);

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL G12: ' || SQLERRM);
END;
/

-- =====================================================
-- G13: REJECT INVALID SCORE
-- =====================================================

PROMPT G13 - INVALID SCORE

BEGIN
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G13: Invalid score accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G13: Invalid score rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G13: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G14: REJECT DIRECT GRADE CHANGE
-- =====================================================

PROMPT G14 - DIRECT GRADE CHANGE

BEGIN
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G14: Direct grade change accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G14: Direct grade change rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G14: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G15: PROTECT COURSE WITH ENROLLMENTS
-- =====================================================

PROMPT G15 - COURSE DELETE PROTECTION

BEGIN
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G15: Course deletion accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G15: Course deletion rejected.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G15: ' || SQLERRM
                );
            END IF;
    END;
END;
/

-- =====================================================
-- G16: MAINTENANCE MODE
-- =====================================================

PROMPT G16 - MAINTENANCE MODE

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE(
            'FAIL G16: Delete accepted during maintenance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS G16: Maintenance mode blocked DELETE.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL G16: ' || SQLERRM
                );
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('FAIL G16: ' || SQLERRM);
END;
/

-- =====================================================
-- G17: AUDIT RECORD COUNTS AND AUDIT REPORT
-- =====================================================

PROMPT G17 - AUDIT RECORD COUNTS

SELECT action,
       COUNT(*) AS total_actions
FROM enrollment_audit
GROUP BY action
ORDER BY action;

BEGIN
    report_pkg.audit_report(
        TIMESTAMP '2000-01-01 00:00:00'
    );
END;
/

-- =====================================================
-- G18: ROLLBACK AND VERIFY ORIGINAL DATABASE STATE
-- =====================================================

PROMPT G18 - ROLLBACK

ROLLBACK;

PROMPT =========================================
PROMPT VERIFY ORIGINAL DATABASE STATE
PROMPT =========================================

SELECT COUNT(*) AS final_students
FROM students;

SELECT COUNT(*) AS final_enrollments
FROM enrollments;

SELECT max_students AS course_115_capacity
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS final_audit_rows
FROM enrollment_audit;

PROMPT =========================================
PROMPT GO-LIVE TEST COMPLETED
PROMPT =========================================
