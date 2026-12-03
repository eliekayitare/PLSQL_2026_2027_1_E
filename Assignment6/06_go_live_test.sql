
-- ============================================
-- ASSIGNMENT 6: GO-LIVE TEST
-- Student: Uwanyana Ornella
-- Student ID: 29204
-- ============================================

SET SERVEROUTPUT ON;

-- G1: Correct all existing grades using the score
BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    DBMS_OUTPUT.PUT_LINE(
        'G1: Rows updated = ' || SQL%ROWCOUNT
    );
END;
/

-- Check that no grade mismatches remain
SELECT COUNT(*) AS grade_mismatches
FROM enrollments e
WHERE e.score IS NOT NULL
AND e.grade <> reg_util_pkg.letter_grade(e.score);


-- G2: Insert a student with unformatted information
INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email
)
VALUES (
    1053,
    '   jane ',
    ' DOE',
    'Jane.Doe@Email.com'
);

-- Verify the student was formatted by the trigger
SELECT student_id, first_name, last_name, email, status
FROM students
WHERE student_id = 1053;
 


-- G3: Reject an invalid email address
BEGIN
    INSERT INTO students (
        student_id, first_name, last_name, email
    )
    VALUES (
        1052, 'Jane', 'Doe', 'jane.doe-at-email'
    );

    DBMS_OUTPUT.PUT_LINE('G3: FAIL - Invalid email was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3: PASS - Invalid email rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
        END IF;
END;
/

-- G4: Reject an invalid student status
BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4: FAIL - Invalid status was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4: PASS - Invalid status rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
        END IF;
END;
/

-- G6: Reject a student with low GPA in a 500-level course
BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1016,
        110
    );

    DBMS_OUTPUT.PUT_LINE('G6: FAIL - Low GPA enrollment was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6: PASS - Low GPA rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
        END IF;
END;
/




-- G7: Student 1049 is already Suspended in the starting data.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'G7: NOT TESTED - Student 1049 is already Suspended.'
    );
END;
/

-- Check the student's enrollment statuses
SELECT enrollment_id, status
FROM enrollments
WHERE student_id = 1049;


-- G8: Reject enrollment for a suspended student
BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1049,
        105
    );

    DBMS_OUTPUT.PUT_LINE('G8: FAIL - Suspended student was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8: PASS - Suspended student rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
        END IF;
END;
/


-- G9: Set course 115 capacity to 3
BEGIN
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G9: Course capacity update allowed.');
END;
/


-- G10: Try to enroll student 1020 in full course 115
BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id
    )
    VALUES (
        (SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments),
        1020,
        115
    );

    DBMS_OUTPUT.PUT_LINE('G10: FAIL - Full course accepted enrollment.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10: PASS - Full course rejected enrollment.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
        END IF;
END;
/


-- G11: Try to reduce course 115 capacity below active enrollments
BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11: FAIL - Capacity was reduced.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11: PASS - Capacity reduction rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
        END IF;
END;
/




-- G12: Test score rounding and automatic grade
-- Using enrollment 1 because G5 cannot create a duplicate enrollment.
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = 1;

    DBMS_OUTPUT.PUT_LINE('G12: Score updated. Check stored score and grade.');
END;
/

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 1;


-- G13: Reject a score above 100
BEGIN
    UPDATE enrollments
    SET score = 105
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G13: FAIL - Invalid score was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13: PASS - Invalid score rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
        END IF;
END;
/


-- G14: Reject changing the grade without changing the score
BEGIN
    UPDATE enrollments
    SET grade = 'A'
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('G14: FAIL - Grade changed independently.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14: PASS - Independent grade change rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
        END IF;
END;
/


-- G15: Reject deleting a course that has enrollments
BEGIN
    DELETE FROM courses
    WHERE course_id = 101;

    DBMS_OUTPUT.PUT_LINE('G15: FAIL - Course with enrollments was deleted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15: PASS - Course deletion rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
        END IF;
END;
/


-- G16: Test maintenance mode
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        DBMS_OUTPUT.PUT_LINE('G16: FAIL - Delete was allowed in maintenance mode.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS - Delete rejected in maintenance mode.');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/




-- G17: Count audit records created during the tests
SELECT action, COUNT(*) AS total_records
FROM enrollment_audit
GROUP BY action
ORDER BY action;

-- Display the audit report
BEGIN
    report_pkg.audit_report;
END;
/


-- G18: Roll back all Go-Live test changes
ROLLBACK;

-- Verify the original data after rollback
SELECT COUNT(*) AS total_students
FROM students;

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_audit_records
FROM enrollment_audit;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;



