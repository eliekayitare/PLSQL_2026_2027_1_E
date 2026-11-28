-- ===========================================
-- FILE    : 05_report_pkg_audit.sql
-- PHASE   : Phase 4 - Audit Report in report_pkg
-- RULES   : R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg AS
-- ===========================================
-- PACKAGE : report_pkg (SPEC)
-- PHASE   : Phase 4 - Audit Report in report_pkg
-- RULES   : R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
-- ===========================================
-- PACKAGE : report_pkg (BODY)
-- PHASE   : Phase 4 - Audit Report in report_pkg
-- RULES   : R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit a
              JOIN enrollments e ON e.enrollment_id = a.enrollment_id
              JOIN students s    ON s.student_id    = a.student_id
              JOIN courses c     ON c.course_id     = a.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status, new_status,
                   old_score,  new_score,
                   old_grade,  new_grade,
                   changed_by,
                   TO_CHAR(changed_at, 'HH24:MI:SS') AS time_str
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY changed_at, audit_id;

        v_enr_rec   c_enrollments%ROWTYPE;
        v_ins_count PLS_INTEGER := 0;
        v_upd_count PLS_INTEGER := 0;
        v_del_count PLS_INTEGER := 0;
        v_found_any BOOLEAN     := FALSE;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (Since: ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr_rec;
            EXIT WHEN c_enrollments%NOTFOUND;
            v_found_any := TRUE;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id || ' | ' ||
                v_enr_rec.student_name || ' | ' || v_enr_rec.course_code
            );

            FOR r_chg IN c_changes(v_enr_rec.enrollment_id) LOOP
                CASE r_chg.action
                    WHEN 'I' THEN v_ins_count := v_ins_count + 1;
                    WHEN 'U' THEN v_upd_count := v_upd_count + 1;
                    WHEN 'D' THEN v_del_count := v_del_count + 1;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r_chg.action ||
                    ' status ' || NVL(r_chg.old_status, 'NULL') || ' -> ' || NVL(r_chg.new_status, 'NULL') ||
                    ' score '  || NVL(TO_CHAR(r_chg.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r_chg.new_score), 'NULL') ||
                    ' grade '  || NVL(r_chg.old_grade, 'NULL') || ' -> ' || NVL(r_chg.new_grade, 'NULL') ||
                    ' | by ' || r_chg.changed_by || ' at ' || r_chg.time_str
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        IF NOT v_found_any THEN
            DBMS_OUTPUT.PUT_LINE('No audit records found since ' ||
                                 TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_ins_count ||
            ', Updates: ' || v_upd_count ||
            ', Deletes: ' || v_del_count
        );
    END audit_report;
END report_pkg;
/