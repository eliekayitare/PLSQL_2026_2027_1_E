-- =====================================================
-- G1: Recalculate existing grades
-- Expected: 71 rows updated and 0 grade mismatches
-- =====================================================
SET SERVEROUTPUT ON;

DECLARE
    v_rows_updated NUMBER;
    v_mismatches NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows_updated := SQL%ROWCOUNT;

    SELECT COUNT(*)
    INTO v_mismatches
    FROM enrollments
    WHERE score IS NOT NULL
      AND NVL(grade, '~') <>
          NVL(reg_util_pkg.letter_grade(score), '~');

    DBMS_OUTPUT.PUT_LINE('Rows updated: ' || v_rows_updated);
    DBMS_OUTPUT.PUT_LINE('Grade mismatches: ' || v_mismatches);

    IF v_rows_updated = 71 AND v_mismatches = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G1: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G1: FAIL');
    END IF;
END;
/


-- =====================================================
-- G2: Test student details validation
-- Expected: Names formatted, email lowercase,
--           and status defaults to Active.
-- =====================================================

DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name  students.last_name%TYPE;
    v_email      students.email%TYPE;
    v_status     students.status%TYPE;
BEGIN
    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        1051,
        '   jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    );

    SELECT first_name, last_name, email, status
    INTO v_first_name, v_last_name, v_email, v_status
    FROM students
    WHERE student_id = 1051;

    DBMS_OUTPUT.PUT_LINE('First name: ' || v_first_name);
    DBMS_OUTPUT.PUT_LINE('Last name: ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Email: ' || v_email);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

    IF v_first_name = 'Jane'
       AND v_last_name = 'Doe'
       AND v_email = 'jane.doe@email.com'
       AND v_status = 'Active'
    THEN
        DBMS_OUTPUT.PUT_LINE('G2: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G2: FAIL');
    END IF;
END;
/


-- =====================================================
-- G3: Test invalid email rejection
-- Expected error: -20101
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            1052,
            'John',
            'Smith',
            'johnemail.com'
        );

        DBMS_OUTPUT.PUT_LINE('G3: FAIL - Invalid email accepted');

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = -20101 THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G3: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G3: FAIL');
            END IF;
    END;
END;
/


-- =====================================================
-- G4: Test invalid student status rejection
-- Expected error: -20101
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4: FAIL - Invalid status accepted');

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G4: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G4: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G5: Test default enrollment values
-- Expected: Today's date and Active status
-- =====================================================

DECLARE
    v_enrollment_date enrollments.enrollment_date%TYPE;
    v_status enrollments.status%TYPE;
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        2001,
        1010,
        103
    );

    SELECT enrollment_date, status
    INTO v_enrollment_date, v_status
    FROM enrollments
    WHERE enrollment_id = 2001;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment date: ' || TO_CHAR(v_enrollment_date, 'DD-MON-YYYY')
    );
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);

    IF TRUNC(v_enrollment_date) = TRUNC(SYSDATE)
       AND v_status = 'Active' THEN
        DBMS_OUTPUT.PUT_LINE('G5: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G5: FAIL');
    END IF;
END;
/

-- =====================================================
-- G6: Test GPA requirement for 500-level courses
-- Expected error: -20109
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            2002,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE(
            'G6: FAIL - Student with low GPA was enrolled'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G6: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G6: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G7: Test automatic enrollment status cascade
-- Expected: 1 enrollment changed to Dropped
-- =====================================================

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

    DBMS_OUTPUT.PUT_LINE(
        'Dropped enrollments: ' || v_dropped_count
    );

    IF v_dropped_count = 1 THEN
        DBMS_OUTPUT.PUT_LINE('G7: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G7: FAIL');
    END IF;
END;
/

-- =====================================================
-- G8: Test inactive student enrollment rejection
-- Expected error: -20102
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            2003,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE(
            'G8: FAIL - Suspended student was allowed to enroll'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G8: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G8: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G9: Test valid course capacity update
-- Expected: Capacity of 3 allowed
-- =====================================================

DECLARE
    v_max_students courses.max_students%TYPE;
    v_active_count NUMBER;
BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = 115;

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = 115
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE('Maximum students: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Active enrollments: ' || v_active_count);

    IF v_max_students = 3 AND v_active_count = 3 THEN
        DBMS_OUTPUT.PUT_LINE('G9: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G9: FAIL');
    END IF;
END;
/

-- =====================================================
-- G10: Test course capacity limit
-- Expected error: -20103
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            2004,
            1020,
            115
        );

        DBMS_OUTPUT.PUT_LINE(
            'G10: FAIL - Course capacity was exceeded'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G10: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G10: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G11: Test minimum course capacity
-- Expected error: -20107
-- =====================================================
DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'G11: FAIL - Capacity was reduced below active enrollments'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G11: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G11: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G12: Test score rounding and grade calculation
-- Expected: Score 87.5, Grade B
-- =====================================================

DECLARE
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = 5;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('Stored score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Grade: ' || v_grade);

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G12: FAIL');
    END IF;
END;
/

-- =====================================================
-- G13: Test invalid score rejection
-- Expected error: -20104
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G13: FAIL - Invalid score was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G13: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G13: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G14: Test manual grade change rejection
-- Expected error: -20105
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G14: FAIL - Manual grade change was accepted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G14: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G14: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G15: Test deletion of a course in use
-- Expected error: -20106
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'G15: FAIL - Course in use was deleted'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G15: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G15: FAIL');
            END IF;
    END;
END;
/

-- =====================================================
-- G16: Test maintenance mode
-- Expected error: -20108
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    -- Enable maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE(
            'G16: FAIL - Enrollment deletion was allowed'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G16: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G16: FAIL');
            END IF;
    END;

    -- Disable maintenance mode
    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
END;
/

-- =====================================================
-- G16: Test maintenance mode
-- Expected error: -20108
-- =====================================================

DECLARE
    v_error_code NUMBER;
BEGIN
    -- Enable maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE(
            'G16: FAIL - Enrollment deletion was allowed'
        );

    EXCEPTION
        WHEN OTHERS THEN
            v_error_code := SQLCODE;

            IF v_error_code = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('Expected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G16: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Unexpected error: ' || v_error_code);
                DBMS_OUTPUT.PUT_LINE('G16: FAIL');
            END IF;
    END;

    -- Disable maintenance mode
    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
END;
/
-- =====================================================
-- G17: Verify Enrollment Audit Records
-- Expected: 1 INSERT, 73 UPDATEs, 0 DELETEs
-- =====================================================
SELECT
    action,
    COUNT(*) AS total
FROM enrollment_audit
GROUP BY action
ORDER BY action;
