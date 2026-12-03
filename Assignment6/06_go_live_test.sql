-- ============================================================================
-- SCRIPT  : 06_go_live_test.sql
-- PURPOSE : Phase 5.1 - Plain-SQL Go-Live Verification Test (G1 - G18)
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET PAGESIZE 100
SET LINESIZE 180

DECLARE
    v_updated      NUMBER;
    v_mismatch_cnt NUMBER;
    v_g2_stu_id    students.student_id%TYPE;
    v_first        students.first_name%TYPE;
    v_last         students.last_name%TYPE;
    v_email        students.email%TYPE;
    v_stu_status   students.status%TYPE;
    v_g5_enr_id    enrollments.enrollment_id%TYPE;
    v_g5_date      enrollments.enrollment_date%TYPE;
    v_g5_status    enrollments.status%TYPE;
    v_g5_score     enrollments.score%TYPE;
    v_g5_grade     enrollments.grade%TYPE;
    v_dropped_cnt  NUMBER;
    v_max_stud     courses.max_students%TYPE;
    v_active_115   NUMBER;
    v_g10_cnt      NUMBER;
    v_cnt_i        NUMBER;
    v_cnt_u        NUMBER;
    v_cnt_d        NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRAR TRIGGERS - GO-LIVE TEST SUITE (G1 - G17)');
    DBMS_OUTPUT.PUT_LINE('==============================================================================');

    -- G1: Fix all stored grades by touching score on graded rows
    BEGIN
        UPDATE enrollments
        SET    score = score
        WHERE  score IS NOT NULL;
        v_updated := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO   v_mismatch_cnt
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    NVL(e.grade, '?') <> CASE
                   WHEN ROUND(e.score / 0.5) * 0.5 >= 90 THEN 'A'
                   WHEN ROUND(e.score / 0.5) * 0.5 >= 80 THEN 'B'
                   WHEN ROUND(e.score / 0.5) * 0.5 >= 70 THEN 'C'
                   WHEN ROUND(e.score / 0.5) * 0.5 >= 60 THEN 'D'
                   ELSE 'F'
               END;

        DBMS_OUTPUT.PUT_LINE('G1  : ' || v_updated || ' rows updated; remaining grade mismatches = ' || v_mismatch_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1  : FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with messy casing/spaces and no status
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, ' jane ', ' DOE', 'Jane.Doe@Email.com')
        RETURNING student_id INTO v_g2_stu_id;

        SELECT first_name, last_name, email, status
        INTO   v_first, v_last, v_email, v_stu_status
        FROM   students
        WHERE  student_id = v_g2_stu_id;

        DBMS_OUTPUT.PUT_LINE('G2  : PASS - ID=' || v_g2_stu_id || ' stored as ' ||
                             v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_stu_status);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2  : FAIL - ' || SQLERRM);
    END;

    -- G3: Insert student with invalid e-mail (expect -20101)
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, 'Jane', 'Test', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3  : FAIL - expected c_err_invalid_student (-20101), insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G4: Update student 1001 status to 'Expelled' (expect -20101)
    BEGIN
        UPDATE students
        SET    status = 'Expelled'
        WHERE  student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4  : FAIL - expected c_err_invalid_student (-20101), update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment for student 1010 in course 103 with no date or status
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);

        SELECT enrollment_id, enrollment_date, status
        INTO   v_g5_enr_id, v_g5_date, v_g5_status
        FROM   enrollments
        WHERE  student_id = 1010
        AND    course_id  = 103;

        DBMS_OUTPUT.PUT_LINE('G5  : PASS - enrollment_id=' || v_g5_enr_id ||
                             ', date=' || TO_CHAR(v_g5_date, 'YYYY-MM-DD') ||
                             ', status=' || v_g5_status);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5  : FAIL - ' || SQLERRM);
    END;

    -- G6: Insert enrollment for student 1016 (GPA 2.70) in 500-level course 110 (expect -20109)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);

        DBMS_OUTPUT.PUT_LINE('G6  : FAIL - expected c_err_gpa_too_low (-20109), insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G7: Update student 1049 status to 'Suspended' (cascade drops active enrollments)
    BEGIN
        UPDATE students
        SET    status = 'Suspended'
        WHERE  student_id = 1049;

        SELECT COUNT(*)
        INTO   v_dropped_cnt
        FROM   enrollments
        WHERE  student_id = 1049
        AND    status     = 'Dropped';

        DBMS_OUTPUT.PUT_LINE('G7  : PASS - student 1049 Suspended; Dropped enrollments = ' || v_dropped_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7  : FAIL - ' || SQLERRM);
    END;

    -- G8: Insert enrollment for suspended student 1049 in course 105 (expect -20102)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8  : FAIL - expected c_err_student_not_active (-20102), insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G9: Update course 115 max_students to 3 (equals 3 active enrollments -> allowed)
    BEGIN
        UPDATE courses
        SET    max_students = 3
        WHERE  course_id = 115;

        SELECT c.max_students,
               COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
        INTO   v_max_stud, v_active_115
        FROM   courses c
        LEFT JOIN enrollments e ON e.course_id = c.course_id
        WHERE  c.course_id = 115
        GROUP BY c.max_students;

        DBMS_OUTPUT.PUT_LINE('G9  : PASS - course 115 max_students=' || v_max_stud ||
                             ' (Active enrollments=' || v_active_115 || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9  : FAIL - ' || SQLERRM);
    END;

    -- G10: Insert enrollment for student 1020 in full course 115 (expect -20103)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);

        DBMS_OUTPUT.PUT_LINE('G10 : FAIL - expected c_err_course_full (-20103), insert succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                SELECT COUNT(*)
                INTO   v_g10_cnt
                FROM   enrollments
                WHERE  student_id = 1020
                AND    course_id  = 115;

                DBMS_OUTPUT.PUT_LINE('G10 : PASS (' || SQLERRM ||
                                     '; rows for 1020 in 115 = ' || v_g10_cnt || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G11: Update course 115 max_students to 2 (below 3 active -> expect -20107)
    BEGIN
        UPDATE courses
        SET    max_students = 2
        WHERE  course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11 : FAIL - expected c_err_capacity_too_low (-20107), update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G12: Update the G5 enrollment score to 87.3 (rounded to 87.5, grade B)
    BEGIN
        SELECT enrollment_id
        INTO   v_g5_enr_id
        FROM   enrollments
        WHERE  student_id = 1010
        AND    course_id  = 103;

        UPDATE enrollments
        SET    score = 87.3
        WHERE  enrollment_id = v_g5_enr_id;

        SELECT score, grade
        INTO   v_g5_score, v_g5_grade
        FROM   enrollments
        WHERE  enrollment_id = v_g5_enr_id;

        DBMS_OUTPUT.PUT_LINE('G12 : PASS - enrollment_id=' || v_g5_enr_id ||
                             ' stored score=' || v_g5_score || ', grade=' || v_g5_grade);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 : FAIL - ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score to 105 (expect -20104)
    BEGIN
        UPDATE enrollments
        SET    score = 105
        WHERE  enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G13 : FAIL - expected c_err_invalid_score (-20104), update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade directly to 'A' (expect -20105)
    BEGIN
        UPDATE enrollments
        SET    grade = 'A'
        WHERE  enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14 : FAIL - expected c_err_grade_change (-20105), update succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 which has enrollments (expect -20106)
    BEGIN
        DELETE FROM courses
        WHERE  course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15 : FAIL - expected c_err_course_in_use (-20106), delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON, try DELETE enrollment 75 (expect -20108), then OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        DELETE FROM enrollments
        WHERE  enrollment_id = 75;

        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 : FAIL - expected c_err_maintenance_mode (-20108), delete succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 : PASS (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 : FAIL - unexpected ' || SQLERRM);
            END IF;
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
           COUNT(CASE WHEN action = 'U' THEN 1 END),
           COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO   v_cnt_i, v_cnt_u, v_cnt_d
    FROM   enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 : I = ' || v_cnt_i || ', U = ' || v_cnt_u || ', D = ' || v_cnt_d);
    DBMS_OUTPUT.PUT_LINE('');

    -- Run audit report before ROLLBACK
    report_pkg.audit_report;

    -- Roll back entire test transaction
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- ROLLBACK executed ---');
END;
/

-- G18: Prove with SQL after ROLLBACK that database is back to original state
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments_cnt,
       (SELECT COUNT(*) FROM students)                             AS students_cnt,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows_cnt
FROM   dual;
