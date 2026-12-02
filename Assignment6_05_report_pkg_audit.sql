-- =========================================================
-- Script  : 05_report_pkg_audit.sql
-- Purpose : Phase 4 - Add audit_report procedure to report_pkg
-- Author  : [Charles IRADUKUNDA] | ID: [20252SEN115]
-- =========================================================

CREATE OR REPLACE PACKAGE report_pkg AS
    -- >>> PASTE YOUR EXISTING ASSIGNMENT 5 PUBLIC DECLARATIONS HERE <<<

    -- Phase 4: Audit report procedure
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    -- >>> PASTE YOUR EXISTING ASSIGNMENT 5 PROCEDURE/FUNCTION BODIES HERE <<<

    -- Phase 4: Audit report procedure
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        -- Explicit outer cursor: distinct enrollments with audit activity since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   NVL(s.first_name || ' ' || s.last_name, 'Student #' || a.student_id) AS student_name,
                   NVL(c.course_code, 'Course #' || a.course_id) AS course_code
              FROM enrollment_audit a
              LEFT JOIN students s ON a.student_id = s.student_id
              LEFT JOIN courses c  ON a.course_id = c.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        -- Parameterized inner cursor: chronological audit events for one enrollment
        CURSOR c_audit_details(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY audit_id;

        v_enr_rec     c_enrollments%ROWTYPE;
        v_ins_count   PLS_INTEGER := 0;
        v_upd_count   PLS_INTEGER := 0;
        v_del_count   PLS_INTEGER := 0;
        v_detail_line VARCHAR2(500);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (Since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        -- Explicit OPEN, FETCH, CLOSE for outer cursor
        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id || ' | ' ||
                v_enr_rec.student_name || ' | ' || v_enr_rec.course_code
            );

            -- Cursor FOR loop for inner cursor
            FOR r_det IN c_audit_details(v_enr_rec.enrollment_id) LOOP
                -- Count actions using CASE inside the loop
                CASE r_det.action
                    WHEN 'I' THEN v_ins_count := v_ins_count + 1;
                    WHEN 'U' THEN v_upd_count := v_upd_count + 1;
                    WHEN 'D' THEN v_del_count := v_del_count + 1;
                END CASE;

                v_detail_line := '  ' || r_det.action || ' | ';

                IF r_det.old_status IS NOT NULL OR r_det.new_status IS NOT NULL THEN
                    v_detail_line := v_detail_line || 'status ' || NVL(r_det.old_status, 'NULL') || ' -> ' || NVL(r_det.new_status, 'NULL') || ' | ';
                END IF;

                IF r_det.old_score IS NOT NULL OR r_det.new_score IS NOT NULL THEN
                    v_detail_line := v_detail_line || 'score ' || NVL(TO_CHAR(r_det.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r_det.new_score), 'NULL') || ' | ';
                END IF;

                IF r_det.old_grade IS NOT NULL OR r_det.new_grade IS NOT NULL THEN
                    v_detail_line := v_detail_line || 'grade ' || NVL(r_det.old_grade, 'NULL') || ' -> ' || NVL(r_det.new_grade, 'NULL') || ' | ';
                END IF;

                v_detail_line := v_detail_line || 'by ' || r_det.changed_by || ' at ' || TO_CHAR(r_det.changed_at, 'HH24:MI:SS');
                DBMS_OUTPUT.PUT_LINE(v_detail_line);
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Summary -> Inserts: ' || v_ins_count || ', Updates: ' || v_upd_count || ', Deletes: ' || v_del_count);
    END audit_report;

END report_pkg;
/
