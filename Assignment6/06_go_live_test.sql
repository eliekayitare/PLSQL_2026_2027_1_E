-- =========================================================
-- ASSIGNMENT 6 - PHASE 5
-- GO-LIVE TEST G1 - G18
-- Name : Nelia Pius Okumu
-- ID   : 28215
-- =========================================================

SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('       ASSIGNMENT 6 - GO LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('       G1 - G18');
    DBMS_OUTPUT.PUT_LINE('============================================');
END;
/

SAVEPOINT GO_LIVE_START;

------------------------------------------------------------
-- G1: REPAIR GRADE MISMATCHES
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G1: GRADE REPAIR ==========');
END;
/

UPDATE enrollments
SET score = score
WHERE score IS NOT NULL;

DECLARE
    v_bad NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_bad
    FROM enrollments
    WHERE score IS NOT NULL
      AND grade <> reg_util_pkg.letter_grade(score);

    DBMS_OUTPUT.PUT_LINE('Grade mismatches after repair: ' || v_bad);
END;
/

------------------------------------------------------------
-- G2: VALID STUDENT
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G2: VALID STUDENT ==========');
END;
/

DECLARE
    v_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id), 0) + 1
    INTO v_id
    FROM students;

    INSERT INTO students
        (student_id, first_name, last_name, email, status)
    VALUES
        (v_id, '  jane  ', ' doe ', 'JANE.DOE@EMAIL.COM', NULL);

    DBMS_OUTPUT.PUT_LINE('Student inserted: ' || v_id);
END;
/

------------------------------------------------------------
-- G3: INVALID EMAIL
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G3: INVALID EMAIL ==========');

    BEGIN
        INSERT INTO students
            (student_id, first_name, last_name, email, status)
        VALUES
            (9998, 'Test', 'Email', 'invalidemail', 'Active');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G4: INVALID STATUS
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G4: INVALID STATUS ==========');

    BEGIN
        INSERT INTO students
            (student_id, first_name, last_name, email, status)
        VALUES
            (9997, 'Test', 'Status',
             'test.status@email.com', 'Unknown');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G5: SCORE ROUNDING + GRADE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G5: SCORE ROUNDING ==========');
END;
/

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = 76;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = 76;

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Grade: ' || v_grade);
END;
/

------------------------------------------------------------
-- G6: 500-LEVEL GPA RULE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G6: GPA RULE ==========');

    BEGIN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id,
             enrollment_date, status)
        VALUES
            (9996, 1016, 110, SYSDATE, 'Active');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G7: STUDENT STATUS CASCADE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G7: STATUS CASCADE ==========');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    DBMS_OUTPUT.PUT_LINE(
        'Student 1049 changed from Active to Suspended.'
    );
END;
/

DECLARE
    v_status VARCHAR2(20);
BEGIN
    SELECT status
    INTO v_status
    FROM enrollments
    WHERE enrollment_id = 59;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment 59 status: ' || v_status
    );
END;
/

------------------------------------------------------------
-- G8: INACTIVE STUDENT ENROLLMENT
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G8: INACTIVE STUDENT ==========');

    BEGIN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id,
             enrollment_date, status)
        VALUES
            (9995, 1049, 101, SYSDATE, 'Active');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G9: COURSE CAPACITY CHANGE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G9: CAPACITY CHANGE ==========');
END;
/

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Course 115 capacity changed to 3.'
    );
END;
/

------------------------------------------------------------
-- G10: COURSE FULL
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G10: COURSE FULL ==========');

    BEGIN
        INSERT INTO enrollments
            (enrollment_id, student_id, course_id,
             enrollment_date, status)
        VALUES
            (9994, 1001, 115, SYSDATE, 'Active');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G11: CAPACITY TOO LOW
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G11: CAPACITY TOO LOW ==========');

    BEGIN
        UPDATE courses
        SET max_students = 1
        WHERE course_id = 115;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G12: SCORE ROUNDING
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G12: SCORE ROUNDING ==========');
END;
/

DECLARE
    v_score NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    UPDATE enrollments
    SET score = 87.3
    WHERE enrollment_id = 76;

    SELECT score, grade
    INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = 76;

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Grade: ' || v_grade);
END;
/

------------------------------------------------------------
-- G13: INVALID SCORE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G13: INVALID SCORE ==========');

    BEGIN
        UPDATE enrollments
        SET score = 101
        WHERE enrollment_id = 76;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G14: GRADE-ONLY CHANGE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G14: GRADE-ONLY CHANGE ==========');

    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 76;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G15: COURSE DELETE PROTECTION
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G15: COURSE DELETE ==========');

    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;
END;
/

------------------------------------------------------------
-- G16: MAINTENANCE MODE
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G16: MAINTENANCE MODE ==========');

    trg_support_pkg.set_maintenance_mode(TRUE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');

    BEGIN
        UPDATE enrollments
        SET score = 80
        WHERE enrollment_id = 76;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);

    DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
END;
/

------------------------------------------------------------
-- G17: AUDIT REPORT
------------------------------------------------------------
BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G17: AUDIT REPORT ==========');

    report_pkg.audit_report(TRUNC(SYSTIMESTAMP));
END;
/

------------------------------------------------------------
-- G18: ROLLBACK
------------------------------------------------------------
BEGIN
    ROLLBACK TO GO_LIVE_START;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== G18: ROLLBACK ==========');
    DBMS_OUTPUT.PUT_LINE('Rollback complete.');
END;
/

------------------------------------------------------------
-- FINAL BASELINE CHECK
------------------------------------------------------------
DECLARE
    v_students NUMBER;
    v_enrollments NUMBER;
    v_audit NUMBER;
    v_capacity NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_students
    FROM students;

    SELECT COUNT(*)
    INTO v_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_audit
    FROM enrollment_audit;

    SELECT max_students
    INTO v_capacity
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========== FINAL BASELINE CHECK ==========');
    DBMS_OUTPUT.PUT_LINE('Students: ' || v_students);
    DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enrollments);
    DBMS_OUTPUT.PUT_LINE('Audit rows: ' || v_audit);
    DBMS_OUTPUT.PUT_LINE('Course 115 capacity: ' || v_capacity);
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/