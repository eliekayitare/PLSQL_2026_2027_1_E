SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- Script : 05_report_pkg_audit.sql
-- Phase  : 4 - Audit Reporting in report_pkg
-- Schema : lecturer (XEPDB1)
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================

-- 4.1. report_pkg specification (with audit_report)
CREATE OR REPLACE PACKAGE report_pkg AS
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_roster(p_course_id IN NUMBER);
    PROCEDURE department_summary(p_dept_name IN VARCHAR2);
    PROCEDURE tuition_report(p_student_id IN NUMBER);
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

-- 4.2. report_pkg body (implementing audit_report)
CREATE OR REPLACE PACKAGE BODY report_pkg AS
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_stu_name   VARCHAR2(200);
        v_stored_gpa students.gpa%TYPE;
        v_calc_gpa   NUMBER;
        v_row_cnt    PLS_INTEGER := 0;
        v_active_cr  NUMBER := 0;

        CURSOR c_enr IS
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.status,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;
    BEGIN
        SELECT
            reg_util_pkg.student_name(student_id),
            gpa
        INTO v_stu_name, v_stored_gpa
        FROM students
        WHERE student_id = p_student_id;

        SELECT ROUND(AVG(score) / 25, 2)
        INTO v_calc_gpa
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        DBMS_OUTPUT.PUT_LINE('=== STUDENT TRANSCRIPT ===');
        DBMS_OUTPUT.PUT_LINE('Student : ' || v_stu_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE(
            'GPA     : Stored=' || NVL(TO_CHAR(v_stored_gpa, '0.00'), 'N/A') ||
            ', Calculated=' || NVL(TO_CHAR(v_calc_gpa, '0.00'), 'N/A')
        );

        FOR r_row IN c_enr LOOP
            v_row_cnt := v_row_cnt + 1;
            IF r_row.status = 'Active' THEN
                v_active_cr := v_active_cr + NVL(r_row.credits, 0);
            END IF;
            DBMS_OUTPUT.PUT_LINE(
                '  ' || r_row.course_code || ' | ' || r_row.course_name ||
                ' | Cr=' || r_row.credits ||
                ' | Status=' || r_row.status ||
                ' | Score=' || NVL(TO_CHAR(r_row.score), '-') ||
                ' | Grade=' || NVL(r_row.grade, '-')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Rows: ' || v_row_cnt || ' | Active Credits: ' || v_active_cr);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
    END student_transcript;

    PROCEDURE course_roster(p_course_id IN NUMBER) IS
        v_code    courses.course_code%TYPE;
        v_name    courses.course_name%TYPE;
        v_max_cap courses.max_students%TYPE;
        v_left    NUMBER;
        v_cnt     PLS_INTEGER := 0;

        CURSOR c_roster IS
            SELECT
                s.student_id,
                reg_util_pkg.student_name(s.student_id) AS full_name,
                e.status,
                e.score,
                e.grade
            FROM enrollments e
            JOIN students s
              ON s.student_id = e.student_id
            WHERE e.course_id = p_course_id
            ORDER BY s.student_id;
    BEGIN
        SELECT course_code, course_name, max_students
        INTO v_code, v_name, v_max_cap
        FROM courses
        WHERE course_id = p_course_id;

        v_left := reg_util_pkg.seats_left(p_course_id);

        DBMS_OUTPUT.PUT_LINE('=== COURSE ROSTER ===');
        DBMS_OUTPUT.PUT_LINE(
            'Course : ' || v_code || ' - ' || v_name ||
            ' | Seats Left: ' || NVL(TO_CHAR(v_left), 'N/A') || '/' || v_max_cap
        );

        FOR r_stu IN c_roster LOOP
            v_cnt := v_cnt + 1;
            DBMS_OUTPUT.PUT_LINE(
                '  ' || r_stu.student_id || ' | ' || r_stu.full_name ||
                ' | ' || r_stu.status ||
                ' | Score=' || NVL(TO_CHAR(r_stu.score), '-') ||
                ' | Grade=' || NVL(r_stu.grade, '-')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total enrolled rows: ' || v_cnt);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Course ID ' || p_course_id || ' not found.');
    END course_roster;

    PROCEDURE department_summary(p_dept_name IN VARCHAR2) IS
        v_cnt PLS_INTEGER := 0;
        CURSOR c_dept IS
            SELECT
                c.course_id,
                c.course_code,
                c.course_name,
                c.max_students,
                COUNT(e.enrollment_id) AS total_enr,
                COUNT(e.score) AS graded_cnt,
                ROUND(AVG(e.score), 1) AS avg_score
            FROM courses c
            JOIN departments d
              ON c.department = d.department_name
            LEFT JOIN enrollments e
              ON e.course_id = c.course_id
            WHERE UPPER(TRIM(d.department_name)) = UPPER(TRIM(p_dept_name))
            GROUP BY
                c.course_id,
                c.course_code,
                c.course_name,
                c.max_students
            ORDER BY c.course_code;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== DEPARTMENT SUMMARY: ' || p_dept_name || ' ===');
        FOR r_c IN c_dept LOOP
            v_cnt := v_cnt + 1;
            DBMS_OUTPUT.PUT_LINE(
                '  ' || r_c.course_code || ' | ' || r_c.course_name ||
                ' | Enr=' || r_c.total_enr ||
                ' | Graded=' || r_c.graded_cnt ||
                ' | Avg=' || NVL(TO_CHAR(r_c.avg_score), '-') ||
                ' | SeatsLeft=' || NVL(TO_CHAR(reg_util_pkg.seats_left(r_c.course_id)), 'N/A')
            );
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Courses listed: ' || v_cnt);
    END department_summary;

    PROCEDURE tuition_report(p_student_id IN NUMBER) IS
        v_stu_name VARCHAR2(200);
        v_credits  NUMBER := 0;
        v_tuition  NUMBER := 0;
    BEGIN
        v_stu_name := reg_util_pkg.student_name(p_student_id);

        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = 'Active';

        v_tuition := v_credits * 150000;

        DBMS_OUTPUT.PUT_LINE('=== TUITION REPORT ===');
        DBMS_OUTPUT.PUT_LINE(
            p_student_id || ' | ' || v_stu_name ||
            ' | Active Credits: ' || v_credits ||
            ' | Tuition: RWF ' || TRIM(TO_CHAR(v_tuition, '999,999,999,999'))
        );
    END tuition_report;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        v_since       TIMESTAMP := NVL(p_since, TRUNC(SYSTIMESTAMP));
        v_enr_id      enrollment_audit.enrollment_id%TYPE;
        v_stu_name    VARCHAR2(200);
        v_course_code courses.course_code%TYPE;

        v_ins_cnt     PLS_INTEGER := 0;
        v_upd_cnt     PLS_INTEGER := 0;
        v_del_cnt     PLS_INTEGER := 0;

        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   reg_util_pkg.student_name(a.student_id) AS student_name,
                   NVL(c.course_code, 'N/A') AS course_code
            FROM enrollment_audit a
            LEFT JOIN courses c
                   ON c.course_id = a.course_id
            WHERE a.changed_at >= v_since
              AND a.enrollment_id IS NOT NULL
            ORDER BY a.enrollment_id;

        CURSOR c_changes (p_enrollment_id NUMBER) IS
            SELECT action,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= v_since
            ORDER BY changed_at, audit_id;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '=== ENROLLMENT AUDIT REPORT (SINCE ' ||
            TO_CHAR(v_since, 'YYYY-MM-DD HH24:MI:SS') || ') ==='
        );

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr_id, v_stu_name, v_course_code;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_id || ' | ' || v_stu_name || ' | ' || v_course_code
            );

            FOR r_chg IN c_changes(v_enr_id) LOOP
                CASE r_chg.action
                    WHEN 'I' THEN v_ins_cnt := v_ins_cnt + 1;
                    WHEN 'U' THEN v_upd_cnt := v_upd_cnt + 1;
                    WHEN 'D' THEN v_del_cnt := v_del_cnt + 1;
                    ELSE NULL;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r_chg.action ||
                    ' score ' || NVL(TO_CHAR(r_chg.old_score), 'NULL') ||
                    ' -> ' || NVL(TO_CHAR(r_chg.new_score), 'NULL') ||
                    ' grade ' || NVL(r_chg.old_grade, 'NULL') ||
                    ' -> ' || NVL(r_chg.new_grade, 'NULL') ||
                    ' | by ' || r_chg.changed_by ||
                    ' at ' || TO_CHAR(r_chg.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_ins_cnt ||
            ', Updates: ' || v_upd_cnt ||
            ', Deletes: ' || v_del_cnt
        );
    END audit_report;
END report_pkg;
/

-- Quick verification call for audit_report
BEGIN
    report_pkg.audit_report;
END;
/