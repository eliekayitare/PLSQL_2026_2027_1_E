-- ===========================================
-- FILE    : 06_go_live_test.sql
-- PHASE   : Phase 5.1 - Go-Live Test (G1 - G18)
-- RULES   : R1 - R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
    v_start_ts   TIMESTAMP := SYSTIMESTAMP;
    v_course_103 courses.course_id%TYPE;
    v_course_105 courses.course_id%TYPE;
    v_course_110 courses.course_id%TYPE;
    v_course_115 courses.course_id%TYPE;
    v_course_101 courses.course_id%TYPE;
    v_enr_g5_id  enrollments.enrollment_id%TYPE;
    v_enr_75_id  enrollments.enrollment_id%TYPE;
    v_cnt        NUMBER;
    v_ins_cnt    NUMBER;
    v_upd_cnt    NUMBER;
    v_del_cnt    NUMBER;
    v_stu_cnt    NUMBER;
    v_enr_cnt    NUMBER;
    v_cap_115    NUMBER;
    v_aud_cnt    NUMBER;

    PROCEDURE log_res(p_test IN VARCHAR2, p_ok IN BOOLEAN, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_test, 5) || ' | ' ||
            CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END ||
            ' | ' || p_msg
        );
    END log_res;
BEGIN
    SELECT course_id INTO v_course_101 FROM courses WHERE course_id = 101;
    SELECT course_id INTO v_course_103 FROM courses WHERE course_id = 103;
    SELECT course_id INTO v_course_105 FROM courses WHERE course_id = 105;
    SELECT course_id INTO v_course_110 FROM courses WHERE course_id = 110;
    SELECT course_id INTO v_course_115 FROM courses WHERE course_id = 115;

    -- G1
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_cnt := SQL%ROWCOUNT;
        log_res('G1', v_cnt = 71, 'Rows updated: ' || v_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G1', FALSE, SQLERRM);
    END;

    -- G2
    DECLARE
        v_new_stu_id students.student_id%TYPE;
        v_fn         students.first_name%TYPE;
        v_ln         students.last_name%TYPE;
        v_em         students.email%TYPE;
        v_st         students.status%TYPE;
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_stu_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu_id, 'jane', 'DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
          INTO v_fn, v_ln, v_em, v_st
          FROM students
         WHERE student_id = v_new_stu_id;

        log_res('G2',
            v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com' AND v_st = 'Active',
            'ID=' || v_new_stu_id || ' | ' || v_fn || ' / ' || v_ln || ' / ' || v_em || ' / ' || v_st
        );
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G2', FALSE, SQLERRM);
    END;

    -- G3
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (9999, 'Test', 'User', 'jane.doe-at-email', 'Active');
        log_res('G3', FALSE, 'Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                log_res('G3', TRUE, SQLERRM);
            ELSE
                log_res('G3', FALSE, SQLERRM);
            END IF;
    END;

    -- G4
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        log_res('G4', FALSE, 'Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                log_res('G4', TRUE, SQLERRM);
            ELSE
                log_res('G4', FALSE, SQLERRM);
            END IF;
    END;

    -- G5
    DECLARE
        v_dt DATE;
        v_st enrollments.status%TYPE;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_g5_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_g5_id, 1010, v_course_103);

        SELECT enrollment_date, status
          INTO v_dt, v_st
          FROM enrollments
         WHERE enrollment_id = v_enr_g5_id;

        log_res('G5',
            TRUNC(v_dt) = TRUNC(SYSDATE) AND v_st = 'Active',
            'ID=' || v_enr_g5_id || ', Date=' || TO_CHAR(v_dt, 'YYYY-MM-DD') || ', Status=' || v_st
        );
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G5', FALSE, SQLERRM);
    END;

    -- G6
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (9998, 1016, v_course_110);
        log_res('G6', FALSE, 'Expected -20109 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                log_res('G6', TRUE, SQLERRM);
            ELSE
                log_res('G6', FALSE, SQLERRM);
            END IF;
    END;

    -- G7
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_cnt
          FROM enrollments
         WHERE student_id = 1049 AND status = 'Dropped';
        log_res('G7', v_cnt = 1, 'Dropped enrollments for 1049: ' || v_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G7', FALSE, SQLERRM);
    END;

    -- G8
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (9997, 1049, v_course_105);
        log_res('G8', FALSE, 'Expected -20102 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                log_res('G8', TRUE, SQLERRM);
            ELSE
                log_res('G8', FALSE, SQLERRM);
            END IF;
    END;

    -- G9
    BEGIN
        UPDATE courses SET max_capacity = 3 WHERE course_id = v_course_115;
        log_res('G9', TRUE, 'Course 115 max_capacity updated to 3');
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G9', FALSE, SQLERRM);
    END;

    -- G10
    DECLARE
        v_enr_g10_id enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_g10_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_g10_id, 1020, v_course_115);

        log_res('G10', FALSE, 'Expected -20103 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                log_res('G10', TRUE, SQLERRM);
            ELSE
                log_res('G10', FALSE, SQLERRM);
            END IF;
    END;

    -- G11
    BEGIN
        UPDATE courses SET max_capacity = 2 WHERE course_id = v_course_115;
        log_res('G11', FALSE, 'Expected -20107 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                log_res('G11', TRUE, SQLERRM);
            ELSE
                log_res('G11', FALSE, SQLERRM);
            END IF;
    END;

    -- G12
    DECLARE
        v_sc enrollments.score%TYPE;
        v_gr enrollments.grade%TYPE;
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr_g5_id;
        SELECT score, grade INTO v_sc, v_gr FROM enrollments WHERE enrollment_id = v_enr_g5_id;
        log_res('G12', v_sc = 87.5 AND v_gr = 'B', 'Score=' || v_sc || ', Grade=' || v_gr);
    EXCEPTION
        WHEN OTHERS THEN
            log_res('G12', FALSE, SQLERRM);
    END;

    -- G13
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        log_res('G13', FALSE, 'Expected -20104 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                log_res('G13', TRUE, SQLERRM);
            ELSE
                log_res('G13', FALSE, SQLERRM);
            END IF;
    END;

    -- G14
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        log_res('G14', FALSE, 'Expected -20105 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                log_res('G14', TRUE, SQLERRM);
            ELSE
                log_res('G14', FALSE, SQLERRM);
            END IF;
    END;

    -- G15
    BEGIN
        DELETE FROM courses WHERE course_id = v_course_101;
        log_res('G15', FALSE, 'Expected -20106 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                log_res('G15', TRUE, SQLERRM);
            ELSE
                log_res('G15', FALSE, SQLERRM);
            END IF;
    END;

    -- G16
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            SELECT enrollment_id INTO v_enr_75_id
              FROM enrollments
             ORDER BY enrollment_id
             OFFSET 74 ROWS FETCH NEXT 1 ROW ONLY;

            DELETE FROM enrollments WHERE enrollment_id = v_enr_75_id;
            log_res('G16', FALSE, 'Expected -20108 but succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    log_res('G16', TRUE, SQLERRM);
                ELSE
                    log_res('G16', FALSE, SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_ins_cnt, v_upd_cnt, v_del_cnt
      FROM enrollment_audit
     WHERE changed_at >= v_start_ts;

    log_res('G17',
        v_ins_cnt = 1 AND v_upd_cnt = 73 AND v_del_cnt = 0,
        'I=' || v_ins_cnt || ', U=' || v_upd_cnt || ', D=' || v_del_cnt
    );

    -- Audit report before ROLLBACK
    report_pkg.audit_report(v_start_ts);

    -- G18: ROLLBACK and verify state
    ROLLBACK;

    SELECT COUNT(*) INTO v_enr_cnt FROM enrollments;
    SELECT COUNT(*) INTO v_stu_cnt FROM students;
    SELECT max_capacity INTO v_cap_115 FROM courses WHERE course_id = v_course_115;
    SELECT COUNT(*) INTO v_aud_cnt FROM enrollment_audit;

    log_res('G18',
        v_enr_cnt = 75 AND v_stu_cnt = 50 AND v_cap_115 = 35 AND v_aud_cnt = 0,
        'Enrollments=' || v_enr_cnt || ', Students=' || v_stu_cnt ||
        ', Course115=' || v_cap_115 || ', AuditRows=' || v_aud_cnt
    );
END;
/