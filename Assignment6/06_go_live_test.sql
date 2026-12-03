-- ===========================================
-- TEST : G1
-- Purpose : Recalculate all existing grades
-- Rules : R5
-- ===========================================

UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

SELECT COUNT(*) AS remaining_grade_mismatches
FROM enrollments
WHERE score IS NOT NULL
  AND NVL(grade, 'NULL') <>
      CASE
          WHEN score >= 90 THEN 'A'
          WHEN score >= 80 THEN 'B'
          WHEN score >= 70 THEN 'C'
          WHEN score >= 60 THEN 'D'
          ELSE 'F'
      END;

      -- ===========================================
-- TEST : G2
-- Purpose : Verify student formatting and defaults
-- Rules : R1
-- ===========================================

INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email
)
VALUES (
    1099,
    '  john ',
    ' DOE  ',
    'JOHN@EXAMPLE.COM'
);

SELECT student_id, first_name, last_name, email, status
FROM students
WHERE student_id = 1099;

-- ===========================================
-- TEST : G3
-- Purpose : Reject invalid email
-- Rules : R1
-- Expected error : -20101
-- ===========================================

BEGIN
    INSERT INTO students (
        student_id, first_name, last_name, email, status
    )
    VALUES (
        1098, 'Test', 'Student', 'invalid-email', 'Active'
    );

    DBMS_OUTPUT.PUT_LINE('G3 FAIL: Invalid email was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20101 THEN
            DBMS_OUTPUT.PUT_LINE('G3 PASS: Invalid email rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/

-- ===========================================
-- TEST : G4
-- Purpose : Reject invalid student status
-- Rules : R1
-- Expected error : -20101
-- ===========================================

BEGIN
    UPDATE students
    SET status = 'Expelled'
    WHERE student_id = 1001;

    DBMS_OUTPUT.PUT_LINE('G4 FAIL: Invalid status was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20101 THEN
            DBMS_OUTPUT.PUT_LINE('G4 PASS: Invalid status rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/

-- ===========================================
-- TEST : G5
-- Purpose : Enroll an active student
-- Rules : R2, R3, R4, R11
-- ===========================================

INSERT INTO enrollments (
    enrollment_id, student_id, course_id, score, grade, status
)
VALUES (
    1001, 1010, 103, NULL, NULL, NULL
);

-- ===========================================
-- TEST : G6
-- Purpose : Reject 500-level enrollment with low GPA
-- Rules : R11
-- Expected error : -20109
-- ===========================================

BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id, score, grade, status
    )
    VALUES (
        1002, 1016, 110, NULL, NULL, NULL
    );

    DBMS_OUTPUT.PUT_LINE('G6 FAIL: Enrollment was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20109 THEN
            DBMS_OUTPUT.PUT_LINE('G6 PASS: Low GPA enrollment rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/

-- ===========================================
-- TEST : G7
-- Purpose : Drop active enrollments when student is suspended
-- Rules : R8
-- ===========================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

SELECT enrollment_id, status
FROM enrollments
WHERE student_id = 1049;

-- ===========================================
-- TEST : G8
-- Purpose : Reject enrollment for suspended student
-- Rules : R3
-- Expected error : -20102
-- ===========================================

BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id, score, grade, status
    )
    VALUES (
        1003, 1049, 105, NULL, NULL, NULL
    );

    DBMS_OUTPUT.PUT_LINE('G8 FAIL: Enrollment was accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20102 THEN
            DBMS_OUTPUT.PUT_LINE('G8 PASS: Suspended student rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/

-- ===========================================
-- TEST : G9
-- Purpose : Allow capacity equal to current active enrollment count
-- Rules : R9
-- ===========================================

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- ===========================================
-- TEST : G10
-- Purpose : Enroll another student in course 115
-- Rules : R4
-- Expected error : -20103
-- ===========================================

BEGIN
    INSERT INTO enrollments (
        enrollment_id, student_id, course_id, score, grade, status
    )
    VALUES (
        1004, 1020, 115, NULL, NULL, NULL
    );

    DBMS_OUTPUT.PUT_LINE('G10 FAIL: Overcapacity enrollment accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20103 THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: Course capacity enforced.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/
-- ===========================================
-- TEST : G11
-- Purpose : Reject capacity below current active enrollment count
-- Rules : R9
-- Expected error : -20107
-- ===========================================

BEGIN
    UPDATE courses
    SET max_students = 2
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('G11 FAIL: Capacity reduction accepted.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20107 THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: Capacity reduction rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 UNEXPECTED ERROR: ' || SQLERRM);
        END IF;
END;
/

-- ===========================================
-- TEST : G12
-- Purpose : Round score and automatically derive grade
-- Rules : R5
-- ===========================================

-- ===========================================
--TEST: G13
-- TRIGGER : trg_enrollments_score
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules : R5
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

UPDATE enrollments
SET score = 105
WHERE enrollment_id = 5;

-- ===========================================
--TEST: G14
-- TRIGGER : trg_enrollments_score
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules : R6
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

UPDATE enrollments
SET grade = 'A'
WHERE enrollment_id = 5;

-- ===========================================
--TEST: G15
-- TRIGGER : trg_courses_protect
-- Table : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules : R9
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

DELETE FROM courses
WHERE course_id = 101;
-- ===========================================
--TEST: G16
-- TRIGGER : trg_enrollments_maintenance
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R10
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments
        WHERE enrollment_id = 75;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'Expected result: ' || SQLERRM
            );
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/
-- ===========================================
--TEST: G17
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

SELECT action,
       COUNT(*) AS audit_count
FROM enrollment_audit
GROUP BY action
ORDER BY action;
-- ===========================================
-- PACKAGE : report_pkg
-- Procedure : audit_report
-- Purpose : Generate enrollment audit report
-- Rules : R7
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

BEGIN
    report_pkg.audit_report(TRUNC(SYSTIMESTAMP) - 1);
END;
/

-- ===========================================
-- G18
-- TEST : RESTORE BASELINE DATA
-- Purpose : Roll back all Go-Live test changes
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

ROLLBACK;

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS student_count
FROM students;

SELECT max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS audit_rows
FROM enrollment_audit;