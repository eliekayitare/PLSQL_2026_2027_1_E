-- Task to do : 05_report_pkg_audit.sql
CREATE OR REPLACE PACKAGE report_pkg AS
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    FUNCTION fmt_num(p_val IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_val IS NULL THEN
            RETURN 'NULL';
        END IF;
        RETURN TO_CHAR(p_val);
    END fmt_num;

    FUNCTION fmt_str(p_val IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        IF p_val IS NULL THEN
            RETURN 'NULL';
        END IF;
        RETURN p_val;
    END fmt_str;

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id
              FROM enrollment_audit a
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        CURSOR c_audits(p_enrollment_id NUMBER) IS
            SELECT a.audit_id,
                   a.enrollment_id,
                   a.action,
                   a.old_status,
                   a.new_status,
                   a.old_score,
                   a.new_score,
                   a.old_grade,
                   a.new_grade,
                   a.changed_by,
                   a.changed_at,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit a
              JOIN students s ON s.student_id = a.student_id
              JOIN courses c  ON c.course_id = a.course_id
             WHERE a.enrollment_id = p_enrollment_id
               AND a.changed_at >= p_since
             ORDER BY a.changed_at, a.audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_inserts       PLS_INTEGER := 0;
        v_updates       PLS_INTEGER := 0;
        v_deletes       PLS_INTEGER := 0;
        v_score_change  VARCHAR2(100);
        v_grade_change  VARCHAR2(100);
        v_time_str      VARCHAR2(20);
        v_line          VARCHAR2(4000);
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '=== ENROLLMENT AUDIT REPORT (SINCE ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') ||
            ') ==='
        );

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enrollment_id;
            EXIT WHEN c_enrollments%NOTFOUND;

            FOR r_aud IN c_audits(v_enrollment_id) LOOP
                CASE r_aud.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                    ELSE NULL;
                END CASE;

                v_score_change := fmt_num(r_aud.old_score) || ' -> ' || fmt_num(r_aud.new_score);
                v_grade_change := fmt_str(r_aud.old_grade) || ' -> ' || fmt_str(r_aud.new_grade);
                v_time_str     := TO_CHAR(r_aud.changed_at, 'HH24:MI:SS');

                v_line := 'Enrollment ' || r_aud.enrollment_id
                          || ' | ' || r_aud.student_name
                          || ' | ' || r_aud.course_code
                          || ' | ' || r_aud.action
                          || ' | score ' || v_score_change
                          || ' | grade ' || v_grade_change
                          || ' | by ' || r_aud.changed_by
                          || ' at ' || v_time_str;

                DBMS_OUTPUT.PUT_LINE(v_line);
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('--- Summary ---');
        DBMS_OUTPUT.PUT_LINE(
            'Inserts: ' || v_inserts ||
            ', Updates: ' || v_updates ||
            ', Deletes: ' || v_deletes
        );
    END audit_report;
END report_pkg;
/