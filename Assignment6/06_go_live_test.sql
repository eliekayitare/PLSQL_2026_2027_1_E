
-- =========================================================
-- ASSIGNMENT 6: PHASE 5 - GO-LIVE TEST
-- File: 06_go_live_test.sql
-- Purpose: Verify database rules using direct SQL statements
-- Author: MANZI KEVIN | ID: 28242
-- =========================================================

SET SERVEROUTPUT ON;

-- Bind variables used to capture generated IDs
VARIABLE g2_student_id NUMBER;
VARIABLE g5_enrollment_id NUMBER;
VARIABLE audit_start_id NUMBER;

-- Remember the existing audit records.
-- Two records already exist from Phase 4.
BEGIN
    SELECT NVL(MAX(audit_id), 0)
    INTO :audit_start_id
    FROM enrollment_audit;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('Starting Go-Live Tests');
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/
-- =========================================================
-- G1: Correct all existing graded enrollment records
-- Expected: 71 rows updated; 0 grade mismatches.
-- =========================================================

DECLARE
    v_rows NUMBER;
    v_mismatches NUMBER;
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    v_rows := SQL%ROWCOUNT;

    SELECT COUNT(*)
    INTO v_mismatches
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

    IF v_rows = 71 AND v_mismatches = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G1 PASS: 71 rows updated; mismatches = 0');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G1 FAIL: Rows updated = ' || v_rows ||
            ', mismatches = ' || v_mismatches
        );
    END IF;
END;
/

-- =========================================================
-- G2: Insert student with formatting problems
-- Expected: Jane / Doe / jane.doe@email.com / Active
-- =========================================================

DECLARE
BEGIN
    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        student_seq.NEXTVAL,
        ' jane ',
        ' DOE',
        'Jane.Doe@Email.com'
    )
    RETURNING student_id INTO :g2_student_id;

    DBMS_OUTPUT.PUT_LINE(
        'G2 PASS: Student inserted with ID ' || :g2_student_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'G2 Expected formatting: Jane / Doe / jane.doe@email.com / Active'
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G3: Reject invalid student email
-- Expected: -20101
-- =========================================================

DECLARE
BEGIN
    INSERT INTO students (
        student_id,
        first_name,
        last_name,
        email
    )
    VALUES (
        student_seq.NEXTVAL,
        'Invalid',
        'Email',
        'jane.doe-at-email'
    );

    DBMS_OUTPUT.PUT_LINE('G3 FAIL: Invalid email was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 PASS: Invalid student rejected (-20101)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G4: Reject invalid student status
-- Expected: -20101
-- =========================================================

DECLARE
BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4 FAIL: Invalid status was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 PASS: Invalid status rejected (-20101)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G5: Insert enrollment with missing date and status
-- Expected: Today's date and Active status
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1010,
        103
    )
    RETURNING enrollment_id INTO :g5_enrollment_id;

    DBMS_OUTPUT.PUT_LINE(
        'G5 PASS: Enrollment inserted with ID ' || :g5_enrollment_id
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G6: Reject low GPA for a 500-level course
-- Expected: -20109
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1016,
        110
    );

    DBMS_OUTPUT.PUT_LINE('G6 FAIL: Low GPA enrollment was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 PASS: Low GPA rejected (-20109)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G7: Suspend student 1049
-- Expected: Active enrollment(s) become Dropped
-- =========================================================

DECLARE
    v_dropped NUMBER;
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    SELECT COUNT(*)
    INTO v_dropped
    FROM enrollments
    WHERE student_id = 1049
      AND status = 'Dropped';

    IF v_dropped >= 1 THEN
        DBMS_OUTPUT.PUT_LINE(
            'G7 PASS: Student suspended; dropped enrollments = ' ||
            v_dropped
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G7 FAIL: No enrollment was changed to Dropped'
        );
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G8: Reject enrollment for inactive student
-- Expected: -20102
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1049,
        105
    );

    DBMS_OUTPUT.PUT_LINE('G8 FAIL: Inactive student was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 PASS: Inactive student rejected (-20102)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G9: Set Course 115 capacity to 3
-- Expected: Allowed
-- =========================================================

DECLARE
BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G9 PASS: Course capacity changed to 3');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G10: Reject enrollment when Course 115 is full
-- Expected: -20103
-- =========================================================

DECLARE
BEGIN
    INSERT INTO enrollments (
        enrollment_id,
        student_id,
        course_id
    )
    VALUES (
        enrollment_seq.NEXTVAL,
        1020,
        115
    );

    DBMS_OUTPUT.PUT_LINE('G10 FAIL: Full course accepted enrollment');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: Full course rejected (-20103)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G11: Reject capacity below active enrollments
-- Expected: -20107
-- =========================================================

DECLARE
BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11 FAIL: Capacity reduction was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: Capacity reduction rejected (-20107)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G12: Update G5 enrollment score
-- Expected: 87.5 and grade B
-- =========================================================

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = :g5_enrollment_id;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = :g5_enrollment_id;

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12 PASS: Score = 87.5; Grade = B');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G12 FAIL: Score = ' || v_score ||
            '; Grade = ' || v_grade
        );
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G13: Reject invalid score
-- Expected: -20104
-- =========================================================

DECLARE
BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G13 FAIL: Invalid score was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 PASS: Invalid score rejected (-20104)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G14: Reject direct grade change
-- Expected: -20105
-- =========================================================

DECLARE
BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G14 FAIL: Direct grade change was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 PASS: Direct grade change rejected (-20105)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G15: Reject deletion of course in use
-- Expected: -20106
-- =========================================================

DECLARE
BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('G15 FAIL: Course deletion was accepted');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 PASS: Course deletion rejected (-20106)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
        END IF;
END;
/

-- =========================================================
-- G16: Maintenance mode blocks enrollment deletion
-- Expected: -20108
-- =========================================================

DECLARE
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('G16 FAIL: Deletion accepted during maintenance');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G16 PASS: Maintenance mode rejected deletion (-20108)'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
END;
/

-- =========================================================
-- G17: Count audit actions generated during this run
-- Expected: I = 1, U = 73, D = 0
-- Excludes the two existing Phase 4 audit records.
-- =========================================================

DECLARE
    v_inserts NUMBER := 0;
    v_updates NUMBER := 0;
    v_deletes NUMBER := 0;
BEGIN
    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO
        v_inserts,
        v_updates,
        v_deletes
    FROM enrollment_audit
    WHERE audit_id > :audit_start_id;

    DBMS_OUTPUT.PUT_LINE('G17 AUDIT ACTION COUNTS');
    DBMS_OUTPUT.PUT_LINE('INSERT actions: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('UPDATE actions: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('DELETE actions: ' || v_deletes);

    IF v_inserts = 1 AND v_updates = 73 AND v_deletes = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17 PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G17 FAIL: Actual counts differ from expected');
    END IF;
END;
/

-- =========================================================
-- AUDIT REPORT BEFORE ROLLBACK
-- =========================================================

BEGIN
    report_pkg.audit_report;
END;
/

-- =========================================================
-- G18: Roll back the complete Go-Live test transaction
-- Expected starting state:
-- 75 enrollments, 50 students, Course 115 capacity 35.
-- Audit table returns to its original 2 records.
-- =========================================================

ROLLBACK;

DECLARE
    v_students NUMBER;
    v_enrollments NUMBER;
    v_audit NUMBER;
    v_capacity NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_students FROM students;
    SELECT COUNT(*) INTO v_enrollments FROM enrollments;
    SELECT COUNT(*) INTO v_audit FROM enrollment_audit;

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G18 ROLLBACK VERIFICATION');
    DBMS_OUTPUT.PUT_LINE('Students: ' || v_students);
    DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enrollments);
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity: ' || v_capacity);
    DBMS_OUTPUT.PUT_LINE('Audit records: ' || v_audit);

    IF v_students = 50
       AND v_enrollments = 75
       AND v_capacity = 35
       AND v_audit = 2
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'G18 PASS: Original data restored; Phase 4 audit records preserved'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'G18 FAIL: Database state differs from the original baseline'
        );
    END IF;
END;
/

-- =========================================================
-- END OF PHASE 5 GO-LIVE TEST
-- =========================================================
