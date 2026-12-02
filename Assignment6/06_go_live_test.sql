-- =====================================================================
-- FILE   : 06_go_live_test.sql
-- PHASE  : 5.1 - Go-Live Test (10 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Plain SQL attacks against STUDENTS / COURSES / ENROLLMENTS, run in a
-- single transaction with each test in its own inner block.  A test
-- that expects an error compares SQLCODE against the matching
-- trg_support_pkg constant and prints PASS or FAIL.  After all tests,
-- audit_report is called, then ROLLBACK, then SQL proves the data is
-- back to its original state (G18).
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF

-- Capture the start time so audit_report only reports THIS session's rows
VARIABLE t_start VARCHAR2(40)
BEGIN
    :t_start := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF');
END;
/

PROMPT ==========================================================
PROMPT  G1 : UPDATE enrollments SET score = score ...
PROMPT       expect many rows updated, 0 grade mismatches after
PROMPT ==========================================================
DECLARE
    v_cnt NUMBER;
BEGIN
    UPDATE enrollments SET score = score WHERE score IS NOT NULL;
    DBMS_OUTPUT.PUT_LINE('G1 : ' || SQL%ROWCOUNT || ' rows updated');

    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments e
    WHERE  e.score IS NOT NULL
    AND    NVL(e.grade,'#') <>
           CASE
               WHEN e.score >= 90 THEN 'A'
               WHEN e.score >= 80 THEN 'B'
               WHEN e.score >= 70 THEN 'C'
               WHEN e.score >= 60 THEN 'D'
               ELSE                    'F'
           END;
    IF v_cnt = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G1 : grade mismatches after = 0 : PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G1 : grade mismatches after = ' || v_cnt || ' : FAIL');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G1 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G2 : INSERT messy student - expect clean values stored
PROMPT ==========================================================
DECLARE
    v_fn  students.first_name%TYPE;
    v_ln  students.last_name%TYPE;
    v_em  students.email%TYPE;
    v_st  students.status%TYPE;
    v_new_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id),0) + 1 INTO v_new_id FROM students;

    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_id, '  jane ', ' DOE', 'Jane.Doe@Email.com');

    SELECT first_name, last_name, email, status
    INTO   v_fn, v_ln, v_em, v_st
    FROM   students WHERE student_id = v_new_id;

    IF v_fn = 'Jane' AND v_ln = 'Doe'
       AND v_em = 'jane.doe@email.com' AND v_st = 'Active' THEN
        DBMS_OUTPUT.PUT_LINE('G2 : stored as ' || v_fn || ' / ' || v_ln
            || ' / ' || v_em || ' / ' || v_st || ' : PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G2 : stored as ' || v_fn || ' / ' || v_ln
            || ' / ' || v_em || ' / ' || v_st || ' : FAIL');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G3 : INSERT student with bad e-mail -> expect -20101
PROMPT ==========================================================
DECLARE
    v_new_id NUMBER;
BEGIN
    SELECT NVL(MAX(student_id),0) + 1 INTO v_new_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_new_id, 'Bad', 'Email', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('G3 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G4 : UPDATE student 1001 status='Expelled' -> expect -20101
PROMPT ==========================================================
BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
    DBMS_OUTPUT.PUT_LINE('G4 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G5 : INSERT enrollment (1010, 103) no date, no status
PROMPT       expect inserted with today + 'Active'
PROMPT ==========================================================
DECLARE
    v_date   enrollments.enrollment_date%TYPE;
    v_status enrollments.status%TYPE;
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);

    SELECT enrollment_date, status INTO v_date, v_status
    FROM   enrollments WHERE student_id = 1010 AND course_id = 103;

    IF TRUNC(v_date) = TRUNC(SYSDATE) AND v_status = 'Active' THEN
        DBMS_OUTPUT.PUT_LINE('G5 : PASS - date=' || TO_CHAR(v_date,'YYYY-MM-DD')
            || ' status=' || v_status);
    ELSE
        DBMS_OUTPUT.PUT_LINE('G5 : FAIL - date=' || TO_CHAR(v_date,'YYYY-MM-DD')
            || ' status=' || v_status);
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G6 : INSERT enrollment (1016, 110) -> expect -20109
PROMPT ==========================================================
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('G6 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G7 : UPDATE student 1049 status='Suspended' -> cascade
PROMPT       expect at least 1 enrollment set to Dropped
PROMPT ==========================================================
DECLARE
    v_cnt NUMBER;
BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments
    WHERE  student_id = 1049 AND status = 'Dropped';

    DBMS_OUTPUT.PUT_LINE('G7 : ' || v_cnt
        || ' enrollment(s) of 1049 are now Dropped : '
        || CASE WHEN v_cnt >= 1 THEN 'PASS' ELSE 'FAIL' END);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G8 : INSERT enrollment (1049, 105) -> expect -20102
PROMPT ==========================================================
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    DBMS_OUTPUT.PUT_LINE('G8 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G9 : UPDATE course 115 SET max_students=3 (= current Active)
PROMPT       expect success
PROMPT ==========================================================
BEGIN
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G9 : PASS - course 115 max_students set to 3');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G10 : INSERT enrollment (1020, 115) -> expect -20103
PROMPT ==========================================================
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('G10 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G11 : UPDATE course 115 SET max_students=2 -> expect -20107
PROMPT ==========================================================
BEGIN
    UPDATE courses SET max_students = 2 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('G11 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G12 : UPDATE G5 enrollment SET score=87.3 -> expect 87.5, B
PROMPT ==========================================================
DECLARE
    v_enr_id NUMBER;
    v_score  NUMBER;
    v_grade  VARCHAR2(2);
BEGIN
    SELECT enrollment_id INTO v_enr_id
    FROM   enrollments WHERE student_id = 1010 AND course_id = 103;

    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr_id;

    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments WHERE enrollment_id = v_enr_id;

    IF v_score = 87.5 AND v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE('G12 : PASS - stored as ' || v_score || ' (' || v_grade || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('G12 : FAIL - stored as ' || v_score || ' (' || v_grade || ')');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 : FAIL : ' || SQLERRM);
END;
/

PROMPT ==========================================================
PROMPT  G13 : UPDATE enrollment 5 SET score=105 -> expect -20104
PROMPT ==========================================================
BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G13 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G14 : UPDATE enrollment 5 SET grade='A' -> expect -20105
PROMPT ==========================================================
BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('G14 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G15 : DELETE course 101 -> expect -20106 (course in use)
PROMPT ==========================================================
BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('G15 : FAIL (no error raised)');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 : PASS (' || SQLCODE || ' as expected)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 : FAIL : ' || SQLERRM);
        END IF;
END;
/

PROMPT ==========================================================
PROMPT  G16 : maintenance mode ON, DELETE enrollment 75, mode OFF
PROMPT       expect -20108 inside, OFF at the end
PROMPT ==========================================================
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        DBMS_OUTPUT.PUT_LINE('G16 : FAIL (no error raised)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 : PASS (' || SQLCODE || ' as expected)');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 : FAIL : ' || SQLERRM);
            END IF;
    END;

    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

PROMPT ==========================================================
PROMPT  G17 : count ENROLLMENT_AUDIT rows by action for THIS run
PROMPT       expect roughly  I=1 (G5), U=73 (G1=71 + G7 cascade=1 + G12=1), D=0
PROMPT ==========================================================
DECLARE
    v_i NUMBER; v_u NUMBER; v_d NUMBER;
BEGIN
    SELECT COUNT(CASE WHEN action='I' THEN 1 END),
           COUNT(CASE WHEN action='U' THEN 1 END),
           COUNT(CASE WHEN action='D' THEN 1 END)
    INTO   v_i, v_u, v_d
    FROM   enrollment_audit
    WHERE  changed_at >= TO_TIMESTAMP(:t_start,'YYYY-MM-DD HH24:MI:SS.FF');

    DBMS_OUTPUT.PUT_LINE('G17 : I=' || v_i || '  U=' || v_u || '  D=' || v_d);
END;
/

PROMPT ==========================================================
PROMPT  Audit report (for the PDF) BEFORE ROLLBACK
PROMPT ==========================================================
DECLARE
    v_ts TIMESTAMP;
BEGIN
    v_ts := TO_TIMESTAMP(:t_start,'YYYY-MM-DD HH24:MI:SS.FF');
    report_pkg.audit_report(v_ts);
END;
/

PROMPT ==========================================================
PROMPT  G18 : ROLLBACK and prove the data is back to original
PROMPT ==========================================================
ROLLBACK;

COLUMN what FORMAT A40
COLUMN cnt  FORMAT 99999

SELECT 'Enrollments'                     AS what, COUNT(*) AS cnt FROM enrollments
UNION ALL
SELECT 'Students',                               COUNT(*)         FROM students
UNION ALL
SELECT 'Course 115 max_students',               max_students      FROM courses WHERE course_id = 115
UNION ALL
SELECT 'ENROLLMENT_AUDIT rows after rollback',  COUNT(*)          FROM enrollment_audit;
