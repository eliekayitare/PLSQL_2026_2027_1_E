-- =============================================================
-- Assignment 6 | Phase 4 : report_pkg with audit_report
-- Author : [Your Name] | ID: [Your ID]
--
-- IMPORTANT: this script re-creates report_pkg. Paste the specification and
-- body of your Assignment 5 procedures/functions where marked, otherwise
-- they will be lost when this script runs.
-- =============================================================

CREATE OR REPLACE PACKAGE report_pkg AS
    -- >>> PASTE the Assignment 5 specification items here <<<

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- >>> PASTE the Assignment 5 body items here <<<

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- outer cursor: distinct enrollments with audit rows since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id,
                            s.first_name || ' ' || s.last_name AS student_name,
                            c.course_code
            FROM   enrollment_audit a
            LEFT JOIN students s ON s.student_id = a.student_id
            LEFT JOIN courses  c ON c.course_id  = a.course_id
            WHERE  a.changed_at >= p_since
            ORDER  BY a.enrollment_id;

        -- inner cursor with parameter: the audit rows of one enrollment
        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER  BY audit_id;

        r_enr     c_enrollments%ROWTYPE;
        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;
    BEGIN
        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO r_enr;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | '
                                 || r_enr.student_name || ' | ' || r_enr.course_code);

            FOR r IN c_changes(r_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r.action
                    || ' | score '  || NVL(TO_CHAR(r.old_score), 'NULL') || ' -> '
                                    || NVL(TO_CHAR(r.new_score), 'NULL')
                    || ' | grade '  || NVL(r.old_grade,  'NULL') || ' -> '
                                    || NVL(r.new_grade,  'NULL')
                    || ' | status ' || NVL(r.old_status, 'NULL') || ' -> '
                                    || NVL(r.new_status, 'NULL')
                    || ' | by ' || r.changed_by
                    || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                CASE r.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts
                             || ' | Updates: ' || v_updates
                             || ' | Deletes: ' || v_deletes);
    END audit_report;

END report_pkg;
/
