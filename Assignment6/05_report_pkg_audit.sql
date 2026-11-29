SET SQLBLANKLINES ON;
-- ============================================================================
-- File:   05_report_pkg_audit.sql
-- Phase:  Phase 4 - Audit Report in report_pkg
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Dukuze Hubert Tobi  ID: 29673
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Package Specification
-- (Keep your existing Assignment 5 procedures/functions here as well)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE report_pkg AS

    -- Phase 4: Audit trail report procedure
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- ----------------------------------------------------------------------------
-- Package Body
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        -- Explicit outer cursor: distinct enrollments changed since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   NVL(s.first_name || ' ' || s.last_name, 'Student #' || a.student_id) AS student_name,
                   NVL(c.course_code, 'Course #' || a.course_id) AS course_code
              FROM enrollment_audit a
              LEFT JOIN students s ON a.student_id = s.student_id
              LEFT JOIN courses  c ON a.course_id  = c.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        v_enrollment_rec c_enrollments%ROWTYPE;

        -- Parameterized inner cursor: chronological audit events for one enrollment
        CURSOR c_audit_details(p_enrollment_id IN enrollment_audit.enrollment_id%TYPE) IS
            SELECT audit_id,
                   action,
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
             ORDER BY changed_at ASC, audit_id ASC;

        -- Action counters
        v_insert_cnt PLS_INTEGER := 0;
        v_update_cnt PLS_INTEGER := 0;
        v_delete_cnt PLS_INTEGER := 0;

        -- Helper strings for formatting transitions
        v_change_desc VARCHAR2(300);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('====================================================================');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enrollment_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_rec.enrollment_id || ' | ' ||
                v_enrollment_rec.student_name || ' | ' ||
                v_enrollment_rec.course_code
            );

            -- Inner cursor FOR loop over changes for this enrollment
            FOR r_aud IN c_audit_details(v_enrollment_rec.enrollment_id) LOOP
                -- Count action types using CASE inside the loop
                CASE r_aud.action
                    WHEN 'I' THEN v_insert_cnt := v_insert_cnt + 1;
                    WHEN 'U' THEN v_update_cnt := v_update_cnt + 1;
                    WHEN 'D' THEN v_delete_cnt := v_delete_cnt + 1;
                    ELSE NULL;
                END CASE;

                -- Build human-readable change summary
                IF r_aud.action = 'I' THEN
                    v_change_desc := 'status ' || NVL(r_aud.new_status, 'NULL') ||
                                     ' score ' || NVL(TO_CHAR(r_aud.new_score), 'NULL') ||
                                     ' grade ' || NVL(r_aud.new_grade, 'NULL');
                ELSIF r_aud.action = 'D' THEN
                    v_change_desc := 'status ' || NVL(r_aud.old_status, 'NULL') ||
                                     ' score ' || NVL(TO_CHAR(r_aud.old_score), 'NULL') ||
                                     ' grade ' || NVL(r_aud.old_grade, 'NULL');
                ELSE
                    v_change_desc := '';
                    IF NVL(r_aud.old_status, '~') <> NVL(r_aud.new_status, '~') THEN
                        v_change_desc := v_change_desc || 'status ' ||
                                         NVL(r_aud.old_status, 'NULL') || ' -> ' ||
                                         NVL(r_aud.new_status, 'NULL') || ' ';
                    END IF;
                    IF r_aud.old_score IS NOT NULL OR r_aud.new_score IS NOT NULL THEN
                        v_change_desc := v_change_desc || 'score ' ||
                                         NVL(TO_CHAR(r_aud.old_score), 'NULL') || ' -> ' ||
                                         NVL(TO_CHAR(r_aud.new_score), 'NULL') || ' ';
                    END IF;
                    IF r_aud.old_grade ISs