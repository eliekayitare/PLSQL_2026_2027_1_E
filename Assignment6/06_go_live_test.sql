-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/06_go_live_test.sql (Phase 5.1)

SET SERVEROUTPUT ON;
SET DEFINE OFF;

DECLARE
    v_start_ts          TIMESTAMP := SYSTIMESTAMP;

    -- Baseline counts before G1-G16
    v_base_enroll_cnt   NUMBER;
    v_base_student_cnt  NUMBER;
    v_base_c115_cap     NUMBER;
    v_base_audit_cnt    NUMBER;

    -- Dynamically discovered IDs
    v_g2_student_id     NUMBER;
    v_g3_student_id     NUMBER;
    v_g5_enroll_id      NUMBER;
    v_g13_enroll_id     NUMBER;
    v_g14_enroll_id     NUMBER;
    v_g16_enroll_id     NUMBER;

    -- G17 audit action counters
    v_cnt_i             NUMBER := 0;
    v_cnt_u             NUMBER := 0;
    v_cnt_d             NUMBER := 0;

    -- Inserts a test student whether or not an EMAIL column exists in STUDENTS
    PROCEDURE insert_test_student(
        p_id         IN NUMBER,
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2,
        p_email      IN VARCHAR2,
        p_status     IN VARCHAR2
    ) IS
        v_has_email NUMBER := 0;
        v_sql       VARCHAR2(1000);
    BEGIN
        SELECT COUNT(*)
        INTO   v_has_email
        FROM   user_tab_cols
        WHERE  table_name  = 'STUDENTS'
          AND  column_name = 'EMAIL';

        IF v_has_email > 0 THEN
            IF p_status IS NULL THEN
                v_sql := 'INSERT INTO students (student_id, first_name, last_name, email, department, gpa) ' ||
                         'VALUES (:1, :2, :3, :4, ''CS'', 3.20)';
                EXECUTE IMMEDIATE v_sql USING p_id, p_first_name, p_last_name, p_email;
            ELSE
                v_sql := 'INSERT INTO students (student_id, first_name, last_name, email, department, gpa, status) ' ||
                         'VALUES (:1, :2, :3, :4, ''CS'', 3.20, :5)';
                EXECUTE IMMEDIATE v_sql USING p_id, p_first_name, p_last_name, p_email, p_status;
            END IF;
        ELSE
            IF p_status IS NULL THEN
                INSERT INTO students (student_id, first_name, last_name, department, gpa)
                VALUES (p_id, p_first_name, p_last_name, 'CS', 3.20);
            ELSE
                INSERT INTO students (student_id, first_name, last_name, department, gpa, status)
                VALUES (p_id, p_first_name, p_last_name, 'CS', 3.20, p_status);
            END IF;
        END IF;
    END insert_test_student;

BEGIN
    -- Capture pre-test baseline state
    SELECT COUNT(*) INTO v_base_enroll_cnt  FROM enrollments;
    SELECT COUNT(*) INTO v_base_student_cnt FROM students;
    SELECT COUNT(*) INTO v_base_audit_cnt   FROM enrollment_audit;

    BEGIN
        SELECT max_students
        INTO   v_base_c115_cap
        FROM   courses
        WHERE  course_id = 115;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_base_c115_cap := NULL;
    END;

    -- Discover IDs dynamically via SQL instead of hardcoding non-existent keys
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_g2_student_id FROM students;
    v_g3_student_id := v_g2_student_id + 1;

    SELECT NVL(MIN(enrollment_id), 0)
    INTO   v_g13_enroll_id
    FROM   enrollments
    WHERE  enrollment_id = 5;
    IF v_g13_enroll_id = 0 THEN
        SELECT MIN(enrollment_id) INTO v_g13_enroll_id FROM enrollments;
    END IF;
    v_g14_enroll_id := v_g13_enroll_id;

    SELECT MAX(enrollment_id)
    INTO   v_g16_enroll_id
    FROM   enrollments
    WHERE  enrollment_id = 75;
    IF v_g16_enroll_id IS NULL THEN
        SELECT MAX(enrollment_id) INTO v_g16_enroll_id FROM enrollments;
    END IF;

    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments
        SET    score = score
        WHERE  score IS NOT NULL;

        DBMS_OUTPUT.PUT_LINE('G1: PASS (rows updated=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL | ' || SQLERRM);
    END;

    -- G2: INSERT student with leading/trailing spaces, email, and no status
    BEGIN
        insert_test_student(v_g2_student_id, '  jane ', ' DOE', 'Jane.Doe@Email.com', NULL);

        FOR r IN (
            SELECT student_id, first_name, last_name, status
            FROM   students
            WHERE  student_id = v_g2_student_id
        ) LOOP
            IF r.first_name = 'Jane' AND r.last_name = 'Doe' AND r.status = 'Active' THEN
                DBMS_OUTPUT.PUT_LINE('G2: PASS (id=' || r.student_id || ', ' ||
                                     r.first_name || ' / ' || r.last_name || ' / ' || r.status || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G2: FAIL | Got ' || r.first_name || ' / ' || r.last_name || ' / ' || r.status);
            END IF;
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL | ' || SQLERRM);
    END;

    -- G3: INSERT student with invalid email 'jane.doe-at-email' -> -20101
    BEGIN
        insert_test_student(v_g3_student_id, 'Jane', 'Doe', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL | Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G4: UPDATE student 1001 SET status = 'Expelled' -> -20101
    BEGIN
        UPDATE students
        SET    status = 'Expelled'
        WHERE  student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4: FAIL | Expected -20101 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G5: INSERT enrollment: student 1010, course 103, no date or status
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enroll_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enroll_id, 1010, 103);

        FOR r IN (
            SELECT enrollment_id, enroll_date, status
            FROM   enrollments
            WHERE  enrollment_id = v_g5_enroll_id
        ) LOOP
            IF TRUNC(r.enroll_date) = TRUNC(SYSDATE) AND r.status = 'Active' THEN
                DBMS_OUTPUT.PUT_LINE('G5: PASS (id=' || r.enrollment_id ||
                                     ', date=' || TO_CHAR(r.enroll_date, 'YYYY-MM-DD') ||
                                     ', status=' || r.status || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G5: FAIL | Got date=' || TO_CHAR(r.enroll_date, 'YYYY-MM-DD') ||
                                     ', status=' || r.status);
            END IF;
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL | ' || SQLERRM);
    END;

    -- G6: INSERT enrollment: student 1016, course 110 -> -20109 (GPA too low)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, status)
        VALUES (v_g5_enroll_id + 1, 1016, 110, TRUNC(SYSDATE), 'Active');

        DBMS_OUTPUT.PUT_LINE('G6: FAIL | Expected -20109 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G7: UPDATE student 1049 SET status = 'Suspended' -> Active enrollments to Dropped
    BEGIN
        UPDATE students
        SET    status = 'Suspended'
        WHERE  student_id = 1049;

        DBMS_OUTPUT.PUT_LINE('G7: PASS (student 1049 set to Suspended; rowcount=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL | ' || SQLERRM);
    END;

    -- G8: INSERT enrollment: student 1049, course 105 -> -20102 (student not active)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, status)
        VALUES (v_g5_enroll_id + 2, 1049, 105, TRUNC(SYSDATE), 'Active');

        DBMS_OUTPUT.PUT_LINE('G8: FAIL | Expected -20102 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G9: UPDATE course 115 SET max_students = 3
    BEGIN
        UPDATE courses
        SET    max_students = 3
        WHERE  course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G9: PASS (rows updated=' || SQL%ROWCOUNT || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL | ' || SQLERRM);
    END;

    -- G10: INSERT enrollment: student 1020, course 115 -> -20103 (course full)
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, status)
        VALUES (v_g5_enroll_id + 3, 1020, 115, TRUNC(SYSDATE), 'Active');

        DBMS_OUTPUT.PUT_LINE('G10: FAIL | Expected -20103 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G11: UPDATE course 115 SET max_students = 2 -> -20107 (capacity too low)
    BEGIN
        UPDATE courses
        SET    max_students = 2
        WHERE  course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11: FAIL | Expected -20107 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3 -> 87.5, grade B
    BEGIN
        UPDATE enrollments
        SET    score = 87.3
        WHERE  enrollment_id = v_g5_enroll_id;

        FOR r IN (
            SELECT score, grade
            FROM   enrollments
            WHERE  enrollment_id = v_g5_enroll_id
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('G12: score=' || r.score || ', grade=' || r.grade);
        END LOOP;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL | ' || SQLERRM);
    END;

    -- G13: UPDATE enrollment SET score = 105 -> -20104 (invalid score)
    BEGIN
        UPDATE enrollments
        SET    score = 105
        WHERE  enrollment_id = v_g13_enroll_id;

        DBMS_OUTPUT.PUT_LINE('G13: FAIL | Expected -20104 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G14: UPDATE enrollment SET grade = 'A' -> -20105 (grade change)
    BEGIN
        UPDATE enrollments
        SET    grade = 'A'
        WHERE  enrollment_id = v_g14_enroll_id;

        DBMS_OUTPUT.PUT_LINE('G14: FAIL | Expected -20105 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G15: DELETE course 101 -> -20106 (course in use)
    BEGIN
        DELETE FROM courses
        WHERE  course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15: FAIL | Expected -20106 but succeeded');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS (SQLCODE=' || SQLCODE || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL | ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON -> DELETE enrollment -> Maintenance mode OFF (-20108)
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE  enrollment_id = v_g16_enroll_id;

            DBMS_OUTPUT.PUT_LINE('G16: FAIL | Expected -20108 but succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16: PASS (SQLCODE=' || SQLCODE || ')');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL | ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            BEGIN
                trg_support_pkg.set_maintenance_mode(FALSE);
            EXCEPTION
                WHEN OTHERS THEN NULL;
            END;
            DBMS_OUTPUT.PUT_LINE('G16: FAIL | ' || SQLERRM);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    FOR r IN (
        SELECT action, COUNT(*) AS cnt
        FROM   enrollment_audit
        WHERE  changed_at >= v_start_ts
        GROUP  BY action
    ) LOOP
        CASE UPPER(TRIM(r.action))
            WHEN 'I' THEN v_cnt_i := r.cnt;
            WHEN 'U' THEN v_cnt_u := r.cnt;
            WHEN 'D' THEN v_cnt_d := r.cnt;
            ELSE NULL;
        END CASE;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('G17: I = ' || v_cnt_i || ', U = ' || v_cnt_u || ', D = ' || v_cnt_d);

    -- Call report_pkg.audit_report before ROLLBACK
    report_pkg.audit_report(p_since => v_start_ts);

    -- G18: ROLLBACK and prove data is back to original state
    ROLLBACK;

    DECLARE
        v_after_enroll_cnt  NUMBER;
        v_after_student_cnt NUMBER;
        v_after_c115_cap    NUMBER;
        v_after_audit_cnt   NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_after_enroll_cnt  FROM enrollments;
        SELECT COUNT(*) INTO v_after_student_cnt FROM students;
        SELECT COUNT(*) INTO v_after_audit_cnt   FROM enrollment_audit;

        BEGIN
            SELECT max_students
            INTO   v_after_c115_cap
            FROM   courses
            WHERE  course_id = 115;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_after_c115_cap := NULL;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'G18 Post-ROLLBACK -> enrollments=' || v_after_enroll_cnt || ' (base=' || v_base_enroll_cnt || ')' ||
            ', students=' || v_after_student_cnt || ' (base=' || v_base_student_cnt || ')' ||
            ', c115_cap=' || NVL(TO_CHAR(v_after_c115_cap), 'N/A') || ' (base=' || NVL(TO_CHAR(v_base_c115_cap), 'N/A') || ')' ||
            ', audit_rows=' || v_after_audit_cnt || ' (base=' || v_base_audit_cnt || ')'
        );
    END;
END;
/

-- SQL Proof after ROLLBACK
SELECT 'ENROLLMENTS' AS tbl_name, COUNT(*) AS row_cnt FROM enrollments
UNION ALL
SELECT 'STUDENTS',                 COUNT(*)          FROM students
UNION ALL
SELECT 'ENROLLMENT_AUDIT',         COUNT(*)          FROM enrollment_audit;

SELECT course_id, course_code, max_students
FROM   courses
WHERE  course_id = 115;

