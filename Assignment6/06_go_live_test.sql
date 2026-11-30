-- =============================================================
-- Assignment 6 | Phase 5 : Go-Live test (plain SQL, one transaction)
-- Author : [Your Name] | ID: [Your ID]
-- Run after scripts 01-05. Everything is rolled back at the end.
-- =============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Snapshot of the original state (used by G18 after the ROLLBACK)
VARIABLE b_enr  NUMBER
VARIABLE b_stu  NUMBER
VARIABLE b_c115 NUMBER
VARIABLE b_aud  NUMBER

DECLARE
    v_start   TIMESTAMP := SYSTIMESTAMP;
    v_graded  NUMBER;
    v_rows    NUMBER;
    v_mis     NUMBER;
    v_sid     NUMBER;
    v_eid     NUMBER;
    v_g5      NUMBER;
    v_before  NUMBER;
    v_after   NUMBER;
    v_text    VARCHAR2(200);
    v_date    DATE;
    v_status  enrollments.status%TYPE;
    v_score   enrollments.score%TYPE;
    v_grade   enrollments.grade%TYPE;
    v_i       NUMBER;
    v_u       NUMBER;
    v_d       NUMBER;

    PROCEDURE pass(p_test IN VARCHAR2, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || ' | PASS | ' || p_msg);
    END pass;

    PROCEDURE fail(p_test IN VARCHAR2, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || ' | FAIL | ' || p_msg);
    END fail;
BEGIN
    SELECT COUNT(*) INTO :b_enr  FROM enrollments;
    SELECT COUNT(*) INTO :b_stu  FROM students;
    SELECT max_students INTO :b_c115 FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO :b_aud  FROM enrollment_audit;

    -- G1: re-save every graded score; grades must all be correct afterwards
    BEGIN
        SELECT COUNT(*) INTO v_graded FROM enrollments WHERE score IS NOT NULL;
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;
        SELECT COUNT(*) INTO v_mis
        FROM  (SELECT e.grade AS stored_grade,
                      CASE WHEN e.score >= 90 THEN 'A'
                           WHEN e.score >= 80 THEN 'B'
                           WHEN e.score >= 70 THEN 'C'
                           WHEN e.score >= 60 THEN 'D'
                           ELSE 'F' END AS correct_grade
               FROM   enrollments e
               WHERE  e.score IS NOT NULL)
        WHERE  stored_grade IS NULL OR stored_grade <> correct_grade;
        IF v_rows = v_graded AND v_mis = 0 THEN
            pass('G1', v_rows || ' rows updated; grade mismatches now ' || v_mis);
        ELSE
            fail('G1', v_rows || ' rows updated of ' || v_graded || '; mismatches ' || v_mis);
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G1', SQLERRM);
    END;

    -- G2: student with messy values, no status
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
        SELECT first_name || '/' || last_name || '/' || email || '/' || status
        INTO   v_text FROM students WHERE student_id = v_sid;
        IF v_text = 'Jane/Doe/jane.doe@email.com/Active' THEN
            pass('G2', 'Stored as ' || v_text);
        ELSE
            fail('G2', 'Stored as ' || v_text);
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G2', SQLERRM);
    END;

    -- G3: invalid e-mail
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid, 'Jane', 'Doe', 'jane.doe-at-email');
        fail('G3', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                pass('G3', SQLERRM);
            ELSE
                fail('G3', SQLERRM);
            END IF;
    END;

    -- G4: invalid status
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        fail('G4', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                pass('G4', SQLERRM);
            ELSE
                fail('G4', SQLERRM);
            END IF;
    END;

    -- G5: enrollment without date and status
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5 FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5, 1010, 103);
        SELECT enrollment_date, status INTO v_date, v_status
        FROM   enrollments WHERE enrollment_id = v_g5;
        IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active' THEN
            pass('G5', 'Enrollment ' || v_g5 || ' inserted with date '
                       || TO_CHAR(v_date, 'YYYY-MM-DD') || ' and status ' || v_status);
        ELSE
            fail('G5', 'Date ' || TO_CHAR(v_date, 'YYYY-MM-DD') || ', status ' || v_status);
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G5', SQLERRM);
    END;

    -- G6: 500-level course, GPA too low
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_eid FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_eid, 1016, 110);
        fail('G6', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                pass('G6', SQLERRM);
            ELSE
                fail('G6', SQLERRM);
            END IF;
    END;

    -- G7: student stops being Active -> Active enrollments become Dropped
    BEGIN
        SELECT COUNT(*) INTO v_before FROM enrollments
        WHERE  student_id = 1049 AND status = 'Active';
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_after FROM enrollments
        WHERE  student_id = 1049 AND status = 'Active';
        IF v_before = 1 AND v_after = 0 THEN
            pass('G7', v_before || ' Active enrollment set to Dropped; Active left: ' || v_after);
        ELSE
            fail('G7', 'Active before ' || v_before || ', after ' || v_after);
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G7', SQLERRM);
    END;

    -- G8: suspended student cannot enrol
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_eid FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_eid, 1049, 105);
        fail('G8', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                pass('G8', SQLERRM);
            ELSE
                fail('G8', SQLERRM);
            END IF;
    END;

    -- G9: capacity of course 115 reduced to its current Active count
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        v_rows := SQL%ROWCOUNT;
        SELECT COUNT(*) INTO v_before FROM enrollments
        WHERE  course_id = 115 AND status = 'Active';
        IF v_rows = 1 THEN
            pass('G9', 'Allowed; course 115 has ' || v_before || ' Active enrollments');
        ELSE
            fail('G9', v_rows || ' rows updated');
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G9', SQLERRM);
    END;

    -- G10: course 115 is now full
    BEGIN
        SELECT COUNT(*) INTO v_before FROM enrollments;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_eid FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_eid, 1020, 115);
        fail('G10', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                SELECT COUNT(*) INTO v_after FROM enrollments;
                IF v_after = v_before THEN
                    pass('G10', SQLERRM || ' | insert undone (' || v_after || ' enrollments)');
                ELSE
                    fail('G10', 'Insert was not undone: ' || v_before || ' -> ' || v_after);
                END IF;
            ELSE
                fail('G10', SQLERRM);
            END IF;
    END;

    -- G11: capacity below current Active enrollments
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        fail('G11', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                pass('G11', SQLERRM);
            ELSE
                fail('G11', SQLERRM);
            END IF;
    END;

    -- G12: score rounding on the G5 enrollment
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
        SELECT score, grade INTO v_score, v_grade
        FROM   enrollments WHERE enrollment_id = v_g5;
        IF v_score = 87.5 AND v_grade = 'B' THEN
            pass('G12', 'Stored as ' || v_score || ', grade ' || v_grade);
        ELSE
            fail('G12', 'Stored as ' || v_score || ', grade ' || v_grade);
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G12', SQLERRM);
    END;

    -- G13: score out of range
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        fail('G13', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                pass('G13', SQLERRM);
            ELSE
                fail('G13', SQLERRM);
            END IF;
    END;

    -- G14: grade changed on its own
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        fail('G14', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                pass('G14', SQLERRM);
            ELSE
                fail('G14', SQLERRM);
            END IF;
    END;

    -- G15: delete a course that has enrollments
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        fail('G15', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                pass('G15', SQLERRM);
            ELSE
                fail('G15', SQLERRM);
            END IF;
    END;

    -- G16: maintenance mode on -> delete refused -> maintenance mode off
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        fail('G16', 'No error raised');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                pass('G16', SQLERRM);
            ELSE
                fail('G16', SQLERRM);
            END IF;
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

    -- G17: audit rows written by this run
    -- Expected U = graded rows (G1) + 1 cascade update (G7) + 1 score update (G12)
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO   v_i, v_u, v_d
        FROM   enrollment_audit
        WHERE  changed_at >= v_start;
        IF v_i = 1 AND v_u = v_graded + 2 AND v_d = 0 THEN
            pass('G17', 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d);
        ELSE
            fail('G17', 'I = ' || v_i || ', U = ' || v_u || ', D = ' || v_d
                        || ' (expected U = ' || (v_graded + 2) || ')');
        END IF;
    EXCEPTION WHEN OTHERS THEN fail('G17', SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('---------- report_pkg.audit_report ----------');
    report_pkg.audit_report(v_start);
END;
/

ROLLBACK;

-- G18: the data is back to its original state
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments,
       (SELECT COUNT(*) FROM students)                             AS students,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows,
       CASE WHEN (SELECT COUNT(*) FROM enrollments) = :b_enr
             AND (SELECT COUNT(*) FROM students)    = :b_stu
             AND (SELECT max_students FROM courses WHERE course_id = 115) = :b_c115
             AND (SELECT COUNT(*) FROM enrollment_audit) = :b_aud
            THEN 'PASS' ELSE 'FAIL' END                            AS g18
FROM   dual;
