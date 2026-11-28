-- ===========================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data - Triggers
-- File   : 05_report_pkg_audit.sql  (Phase 4)
-- Author : Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- report_pkg is re-created with the new procedure audit_report.

CREATE OR REPLACE PACKAGE report_pkg AS
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- outer cursor: the distinct enrollments that have audit rows since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id, a.student_id, a.course_id
            FROM   enrollment_audit a
            WHERE  a.changed_at >= p_since
            ORDER  BY a.enrollment_id;

        -- inner cursor with a parameter: the audit rows of one enrollment, in order
        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action, old_score, new_score, old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at >= p_since
            ORDER  BY audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_id    enrollment_audit.student_id%TYPE;
        v_course_id     enrollment_audit.course_id%TYPE;
        v_name          VARCHAR2(101);
        v_code          courses.course_code%TYPE;
        v_inserts       PLS_INTEGER := 0;
        v_updates       PLS_INTEGER := 0;
        v_deletes       PLS_INTEGER := 0;
    BEGIN
        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enrollment_id, v_student_id, v_course_id;
            EXIT WHEN c_enrollments%NOTFOUND;

            SELECT s.first_name || ' ' || s.last_name, c.course_code
            INTO   v_name, v_code
            FROM   students s, courses c
            WHERE  s.student_id = v_student_id
            AND    c.course_id  = v_course_id;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enrollment_id || ' | ' || v_name || ' | ' || v_code);

            FOR r IN c_changes(v_enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || r.action ||
                    ' | score ' || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-') ||
                    ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-') ||
                    ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                v_inserts := v_inserts + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('Reported: ' || v_inserts || ' insert(s), ' ||
                             v_updates || ' update(s), ' || v_deletes || ' delete(s)');
    END audit_report;
END report_pkg;
/
