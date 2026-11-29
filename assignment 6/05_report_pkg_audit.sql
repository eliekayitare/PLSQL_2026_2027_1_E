
-- 05_report_pkg_audit.sql
-- Phase 4: Add audit_report procedure to report_pkg


CREATE OR REPLACE PACKAGE report_pkg AS
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit a
              LEFT JOIN enrollments e ON e.enrollment_id = a.enrollment_id
              LEFT JOIN students s    ON s.student_id    = NVL(e.student_id, a.student_id)
              LEFT JOIN courses c     ON c.course_id     = NVL(e.course_id, a.course_id)
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status, new_status,
                   old_score,  new_score,
                   old_grade,  new_grade,
                   changed_by, changed_at
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY changed_at, audit_id;

        v_enr c_enrollments%ROWTYPE;
        v_ins PLS_INTEGER := 0;
        v_upd PLS_INTEGER := 0;
        v_del PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                                 NVL(v_enr.student_name, 'Unknown') || ' | ' ||
                                 NVL(v_enr.course_code, 'Unknown'));

            FOR r_chg IN c_changes(v_enr.enrollment_id) LOOP
                CASE r_chg.action
                    WHEN 'I' THEN v_ins := v_ins + 1;
                    WHEN 'U' THEN v_upd := v_upd + 1;
                    WHEN 'D' THEN v_del := v_del + 1;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r_chg.action ||
                    ' score ' || NVL(TO_CHAR(r_chg.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r_chg.new_score), 'NULL') ||
                    ' grade ' || NVL(r_chg.old_grade, 'NULL') || ' -> ' || NVL(r_chg.new_grade, 'NULL') ||
                    ' status ' || NVL(r_chg.old_status, 'NULL') || ' -> ' || NVL(r_chg.new_status, 'NULL') ||
                    ' | by ' || r_chg.changed_by ||
                    ' at ' || TO_CHAR(r_chg.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('Summary -> Inserts: ' || v_ins ||
                             ', Updates: ' || v_upd ||
                             ', Deletes: ' || v_del);
    END audit_report;
END report_pkg;
/
