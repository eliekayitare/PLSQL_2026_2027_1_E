-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/05_report_pkg_audit.sql (Phase 4.1)

CREATE OR REPLACE PACKAGE report_pkg AS
    -- Include any existing Assignment 5 public procedures/functions here as needed.
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments (cp_since TIMESTAMP) IS
            SELECT DISTINCT
                   ea.enrollment_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
            FROM   enrollment_audit ea
            JOIN   students s
                   ON s.student_id = ea.student_id
            JOIN   courses c
                   ON c.course_id = ea.course_id
            WHERE  ea.changed_at >= cp_since
            ORDER  BY ea.enrollment_id;

        CURSOR c_audit_rows (cp_enrollment_id NUMBER, cp_since TIMESTAMP) IS
            SELECT ea.audit_id,
                   ea.action,
                   ea.old_status,
                   ea.new_status,
                   ea.old_score,
                   ea.new_score,
                   ea.old_grade,
                   ea.new_grade,
                   ea.changed_by,
                   ea.changed_at
            FROM   enrollment_audit ea
            WHERE  ea.enrollment_id = cp_enrollment_id
              AND  ea.changed_at >= cp_since
            ORDER  BY ea.changed_at,
                      ea.audit_id;

        v_enr_rec     c_enrollments%ROWTYPE;
        v_inserts     PLS_INTEGER := 0;
        v_updates     PLS_INTEGER := 0;
        v_deletes     PLS_INTEGER := 0;
        v_detail_line VARCHAR2(500);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== AUDIT REPORT (since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments(p_since);
        LOOP
            FETCH c_enrollments INTO v_enr_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id ||
                ' | ' || v_enr_rec.student_name ||
                ' | ' || v_enr_rec.course_code
            );

            FOR r_aud IN c_audit_rows(v_enr_rec.enrollment_id, p_since) LOOP
                CASE UPPER(TRIM(r_aud.action))
                    WHEN 'I' THEN
                        v_inserts := v_inserts + 1;
                        v_detail_line := 'status ' || NVL(r_aud.old_status, 'NULL') || ' -> ' || NVL(r_aud.new_status, 'NULL') ||
                                         ' | score '  || NVL(TO_CHAR(r_aud.old_score, 'FM990.0####'), 'NULL') || ' -> ' || NVL(TO_CHAR(r_aud.new_score, 'FM990.0####'), 'NULL') ||
                                         ' | grade '  || NVL(r_aud.old_grade, 'NULL') || ' -> ' || NVL(r_aud.new_grade, 'NULL');
                    WHEN 'U' THEN
                        v_updates := v_updates + 1;
                        v_detail_line := 'score '  || NVL(TO_CHAR(r_aud.old_score, 'FM990.0####'), 'NULL') || ' -> ' || NVL(TO_CHAR(r_aud.new_score, 'FM990.0####'), 'NULL') ||
                                         ' | grade '  || NVL(r_aud.old_grade, 'NULL') || ' -> ' || NVL(r_aud.new_grade, 'NULL') ||
                                         ' | status ' || NVL(r_aud.old_status, 'NULL') || ' -> ' || NVL(r_aud.new_status, 'NULL');
                    WHEN 'D' THEN
                        v_deletes := v_deletes + 1;
                        v_detail_line := 'status ' || NVL(r_aud.old_status, 'NULL') || ' -> ' || NVL(r_aud.new_status, 'NULL') ||
                                         ' | score '  || NVL(TO_CHAR(r_aud.old_score, 'FM990.0####'), 'NULL') || ' -> ' || NVL(TO_CHAR(r_aud.new_score, 'FM990.0####'), 'NULL') ||
                                         ' | grade '  || NVL(r_aud.old_grade, 'NULL') || ' -> ' || NVL(r_aud.new_grade, 'NULL');
                    ELSE
                        v_detail_line := 'action=' || NVL(r_aud.action, '?');
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r_aud.action || ' | ' || v_detail_line ||
                    ' | by ' || NVL(r_aud.changed_by, USER) ||
                    ' at ' || TO_CHAR(r_aud.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_inserts ||
            ', Updates: ' || v_updates ||
            ', Deletes: ' || v_deletes
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/


-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- Quick Test for report_pkg.audit_report (Phase 4.1)
SET SERVEROUTPUT ON;

BEGIN
    -- Call with explicit timestamp covering today's audit entries
    report_pkg.audit_report(p_since => TRUNC(SYSTIMESTAMP));
END;
/

