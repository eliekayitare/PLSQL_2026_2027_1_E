SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_start     TIMESTAMP := SYSTIMESTAMP;
    v_rows      NUMBER;
    v_n         NUMBER;
    v_m         NUMBER;
    v_code      NUMBER;
    v_msg       VARCHAR2(500);
    v_sid       students.student_id%TYPE;
    v_next      enrollments.enrollment_id%TYPE;
    v_g5        enrollments.enrollment_id%TYPE;
    v_first     students.first_name%TYPE;
    v_last      students.last_name%TYPE;
    v_email     students.email%TYPE;
    v_status    students.status%TYPE;
    v_date      enrollments.enrollment_date%TYPE;
    v_score     enrollments.score%TYPE;
    v_grade     enrollments.grade%TYPE;
    v_ins       NUMBER;
    v_upd       NUMBER;
    v_del       NUMBER;

    PROCEDURE show(p_test IN VARCHAR2, p_stmt IN VARCHAR2, p_expected IN VARCHAR2,
                   p_actual IN VARCHAR2, p_pass IN BOOLEAN) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || ' | ' || p_stmt);
        DBMS_OUTPUT.PUT_LINE('    Expected: ' || p_expected);
        DBMS_OUTPUT.PUT_LINE('    Actual  : ' || p_actual);
        DBMS_OUTPUT.PUT_LINE('    Result  : ' || CASE WHEN p_pass THEN 'PASS' ELSE 'FAIL' END);
        DBMS_OUTPUT.PUT_LINE('');
    END show;

    PROCEDURE expect_error(p_test IN VARCHAR2, p_stmt IN VARCHAR2, p_label IN VARCHAR2,
                           p_expected_code IN PLS_INTEGER, p_sqlcode IN NUMBER,
                           p_sqlerrm IN VARCHAR2, p_extra IN BOOLEAN DEFAULT TRUE) IS
    BEGIN
        IF p_sqlcode = p_expected_code AND p_extra THEN
            DBMS_OUTPUT.PUT_LINE(p_test || ' | ' || p_stmt);
            DBMS_OUTPUT.PUT_LINE('    Expected: ' || p_label);
            DBMS_OUTPUT.PUT_LINE('    Actual  : ' || p_sqlerrm);
            DBMS_OUTPUT.PUT_LINE('    Result  : PASS');
            DBMS_OUTPUT.PUT_LINE('');
        ELSE
            show(p_test, p_stmt, p_label, p_sqlerrm, FALSE);
        END IF;
    END expect_error;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== GO-LIVE TEST ==========');
    DBMS_OUTPUT.PUT_LINE('');

    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows := SQL%ROWCOUNT;
        SELECT COUNT(*)
          INTO v_m
          FROM enrollments e
         WHERE e.score IS NOT NULL
           AND (e.grade IS NULL
                OR e.grade <> CASE
                                  WHEN e.score >= 90 THEN 'A'
                                  WHEN e.score >= 80 THEN 'B'
                                  WHEN e.score >= 70 THEN 'C'
                                  WHEN e.score >= 60 THEN 'D'
                                  ELSE 'F'
                              END);
        show('G1', 'UPDATE enrollments SET score = score WHERE score IS NOT NULL',
             '71 rows updated; grade-mismatch query returns 0',
             v_rows || ' rows updated; grade-mismatch query returns ' || v_m,
             v_rows = 71 AND v_m = 0);
    EXCEPTION
        WHEN OTHERS THEN
            show('G1', 'UPDATE enrollments SET score = score', '71 rows updated', SQLERRM, FALSE);
    END;

    BEGIN
        SELECT MAX(student_id) + 1 INTO v_sid FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid, ' jane ', ' DOE', 'Jane.Doe@Email.com');
        SELECT first_name, last_name, email, status
          INTO v_first, v_last, v_email, v_status
          FROM students
         WHERE student_id = v_sid;
        show('G2', 'INSERT student '' jane '', '' DOE'', ''Jane.Doe@Email.com'', no status',
             'Jane / Doe / jane.doe@email.com / Active',
             v_first || ' / ' || v_last || ' / ' || v_email || ' / ' || v_status,
             v_first = 'Jane' AND v_last = 'Doe' AND v_email = 'jane.doe@email.com' AND v_status = 'Active');
    EXCEPTION
        WHEN OTHERS THEN
            show('G2', 'INSERT student '' jane '', '' DOE''', 'Jane / Doe / jane.doe@email.com / Active', SQLERRM, FALSE);
    END;

    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_sid + 1, 'Jane', 'Doe', 'jane.doe-at-email');
        show('G3', 'INSERT student with e-mail ''jane.doe-at-email''', '-20101 (invalid student)',
             'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G3', 'INSERT student with e-mail ''jane.doe-at-email''', '-20101 (invalid student)',
                         trg_support_pkg.c_err_invalid_student, v_code, v_msg);
    END;

    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        show('G4', 'UPDATE student 1001 SET status = ''Expelled''', '-20101 (invalid student)',
             'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G4', 'UPDATE student 1001 SET status = ''Expelled''', '-20101 (invalid student)',
                         trg_support_pkg.c_err_invalid_student, v_code, v_msg);
    END;

    BEGIN
        SELECT MAX(enrollment_id) + 1 INTO v_g5 FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5, 1010, 103);
        SELECT status, enrollment_date INTO v_status, v_date
          FROM enrollments
         WHERE enrollment_id = v_g5;
        show('G5', 'INSERT enrollment: student 1010, course 103, no date or status',
             'Inserted with today''s date and status Active',
             'status ' || v_status || ', date ' || TO_CHAR(v_date, 'YYYY-MM-DD'),
             v_status = 'Active' AND TRUNC(v_date) = TRUNC(SYSDATE));
    EXCEPTION
        WHEN OTHERS THEN
            show('G5', 'INSERT enrollment: student 1010, course 103', 'Inserted, Active, today', SQLERRM, FALSE);
    END;

    BEGIN
        SELECT MAX(enrollment_id) + 1 INTO v_next FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next, 1016, 110);
        show('G6', 'INSERT enrollment: student 1016, course 110', '-20109 (GPA too low)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G6', 'INSERT enrollment: student 1016, course 110', '-20109 (GPA too low)',
                         trg_support_pkg.c_err_gpa_too_low, v_code, v_msg);
    END;

    BEGIN
        SELECT COUNT(*) INTO v_n FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
        SELECT COUNT(*) INTO v_m FROM enrollments WHERE student_id = 1049 AND status = 'Active';
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_rows FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
        SELECT COUNT(*) INTO v_ins FROM enrollments WHERE student_id = 1049 AND status = 'Active';
        show('G7', 'UPDATE student 1049 SET status = ''Suspended''', '1 enrollment set to Dropped',
             (v_rows - v_n) || ' enrollment(s) set to Dropped, ' || v_ins || ' still Active',
             v_m = 1 AND v_rows - v_n = 1 AND v_ins = 0);
    EXCEPTION
        WHEN OTHERS THEN
            show('G7', 'UPDATE student 1049 SET status = ''Suspended''', '1 enrollment set to Dropped', SQLERRM, FALSE);
    END;

    BEGIN
        SELECT MAX(enrollment_id) + 1 INTO v_next FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next, 1049, 105);
        show('G8', 'INSERT enrollment: student 1049, course 105', '-20102 (student not active)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G8', 'INSERT enrollment: student 1049, course 105', '-20102 (student not active)',
                         trg_support_pkg.c_err_student_not_active, v_code, v_msg);
    END;

    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        v_rows := SQL%ROWCOUNT;
        show('G9', 'UPDATE course 115 SET max_students = 3', 'Allowed (3 Active enrollments)',
             v_rows || ' row updated, no error', v_rows = 1);
    EXCEPTION
        WHEN OTHERS THEN
            show('G9', 'UPDATE course 115 SET max_students = 3', 'Allowed (3 Active enrollments)', SQLERRM, FALSE);
    END;

    BEGIN
        SELECT COUNT(*) INTO v_n FROM enrollments WHERE course_id = 115;
        SELECT MAX(enrollment_id) + 1 INTO v_next FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next, 1020, 115);
        show('G10', 'INSERT enrollment: student 1020, course 115', '-20103 (course full); insert undone',
             'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            SELECT COUNT(*) INTO v_m FROM enrollments WHERE course_id = 115;
            expect_error('G10', 'INSERT enrollment: student 1020, course 115',
                         '-20103 (course full); insert undone',
                         trg_support_pkg.c_err_course_full, v_code,
                         v_msg || ' [rows in course 115: before ' || v_n || ', after ' || v_m || ']',
                         v_m = v_n);
    END;

    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        show('G11', 'UPDATE course 115 SET max_students = 2', '-20107 (capacity too low)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G11', 'UPDATE course 115 SET max_students = 2', '-20107 (capacity too low)',
                         trg_support_pkg.c_err_capacity_too_low, v_code, v_msg);
    END;

    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5;
        SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_g5;
        show('G12', 'UPDATE the G5 enrollment SET score = 87.3', 'Stored as 87.5, grade B',
             'Stored as ' || v_score || ', grade ' || v_grade,
             v_score = 87.5 AND v_grade = 'B');
    EXCEPTION
        WHEN OTHERS THEN
            show('G12', 'UPDATE the G5 enrollment SET score = 87.3', 'Stored as 87.5, grade B', SQLERRM, FALSE);
    END;

    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        show('G13', 'UPDATE enrollment 5 SET score = 105', '-20104 (invalid score)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G13', 'UPDATE enrollment 5 SET score = 105', '-20104 (invalid score)',
                         trg_support_pkg.c_err_invalid_score, v_code, v_msg);
    END;

    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        show('G14', 'UPDATE enrollment 5 SET grade = ''A''', '-20105 (grade change)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G14', 'UPDATE enrollment 5 SET grade = ''A''', '-20105 (grade change)',
                         trg_support_pkg.c_err_grade_change, v_code, v_msg);
    END;

    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        show('G15', 'DELETE course 101', '-20106 (course in use)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G15', 'DELETE course 101', '-20106 (course in use)',
                         trg_support_pkg.c_err_course_in_use, v_code, v_msg);
    END;

    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = 75;
        show('G16', 'Maintenance mode on, DELETE enrollment 75, maintenance mode off',
             '-20108 (maintenance mode)', 'No error', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE; v_msg := SQLERRM;
            expect_error('G16', 'Maintenance mode on, DELETE enrollment 75, maintenance mode off',
                         '-20108 (maintenance mode)',
                         trg_support_pkg.c_err_maintenance_mode, v_code, v_msg);
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);

    BEGIN
        SELECT NVL(SUM(CASE action WHEN 'I' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'U' THEN 1 ELSE 0 END), 0),
               NVL(SUM(CASE action WHEN 'D' THEN 1 ELSE 0 END), 0)
          INTO v_ins, v_upd, v_del
          FROM enrollment_audit;
        show('G17', 'Count ENROLLMENT_AUDIT rows by action for this run', 'I = 1, U = 73, D = 0',
             'I = ' || v_ins || ', U = ' || v_upd || ', D = ' || v_del,
             v_ins = 1 AND v_upd = 73 AND v_del = 0);
    EXCEPTION
        WHEN OTHERS THEN
            show('G17', 'Count ENROLLMENT_AUDIT rows by action', 'I = 1, U = 73, D = 0', SQLERRM, FALSE);
    END;

    DBMS_OUTPUT.PUT_LINE('========== AUDIT REPORT ==========');
    report_pkg.audit_report(v_start);
END;
/

ROLLBACK;

DECLARE
    v_enr    NUMBER;
    v_stu    NUMBER;
    v_max    NUMBER;
    v_audit  NUMBER;
    v_jane   NUMBER;
    v_status students.status%TYPE;
    v_ok     BOOLEAN;
BEGIN
    SELECT COUNT(*) INTO v_enr FROM enrollments;
    SELECT COUNT(*) INTO v_stu FROM students;
    SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_audit FROM enrollment_audit;
    SELECT COUNT(*) INTO v_jane FROM students WHERE LOWER(email) = 'jane.doe@email.com';
    SELECT status INTO v_status FROM students WHERE student_id = 1049;

    v_ok := v_enr = 75 AND v_stu = 50 AND v_max = 35 AND v_audit = 0 AND v_jane = 0 AND v_status = 'Active';

    DBMS_OUTPUT.PUT_LINE('G18 | After ROLLBACK');
    DBMS_OUTPUT.PUT_LINE('    Expected: 75 enrollments, 50 students, course 115 back to 35 seats, no audit rows');
    DBMS_OUTPUT.PUT_LINE('    Actual  : ' || v_enr || ' enrollments, ' || v_stu || ' students, course 115 has '
                         || v_max || ' seats, ' || v_audit || ' audit rows, test student rows ' || v_jane
                         || ', student 1049 is ' || v_status);
    DBMS_OUTPUT.PUT_LINE('    Result  : ' || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
END;
/
