
CREATE OR REPLACE PACKAGE report_pkg AS
    -- Purpose : Print an audit trail report of ENROLLMENT_AUDIT changes since p_since.
    -- Params  : p_since (IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
    -- Rules   : R7 (Audit trail reporting)
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   NVL(s.first_name || ' ' || s.last_name, 'Unknown Student') AS student_name,
                   NVL(c.course_code, 'N/A') AS course_code
              FROM enrollment_audit a
              LEFT JOIN students s ON s.student_id = a.student_id
              LEFT JOIN courses  c ON c.course_id  = a.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        CURSOR c_changes(p_enrollment_id IN NUMBER) IS
            SELECT a.audit_id,
                   a.action,
                   a.old_status,
                   a.new_status,
                   a.old_score,
                   a.new_score,
                   a.old_grade,
                   a.new_grade,
                   a.changed_by,
                   a.changed_at
              FROM enrollment_audit a
             WHERE a.enrollment_id = p_enrollment_id
               AND a.changed_at >= p_since
             ORDER BY a.changed_at, a.audit_id;

        v_enr_rec    c_enrollments%ROWTYPE;
        v_ins_count  PLS_INTEGER := 0;
        v_upd_count  PLS_INTEGER := 0;
        v_del_count  PLS_INTEGER := 0;
        v_detail_txt VARCHAR2(400);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id || ' | ' ||
                v_enr_rec.student_name || ' | ' || v_enr_rec.course_code
            );

            FOR chg IN c_changes(v_enr_rec.enrollment_id) LOOP
                CASE chg.action
                    WHEN 'I' THEN
                        v_ins_count  := v_ins_count + 1;
                        v_detail_txt := 'status -> ' || NVL(chg.new_status, 'NULL') ||
                                        ', score -> ' || NVL(TO_CHAR(chg.new_score), 'NULL') ||
                                        ', grade -> ' || NVL(chg.new_grade, 'NULL');
                    WHEN 'U' THEN
                        v_upd_count  := v_upd_count + 1;
                        v_detail_txt := 'score ' || NVL(TO_CHAR(chg.old_score), 'NULL') ||
                                        ' -> ' || NVL(TO_CHAR(chg.new_score), 'NULL') ||
                                        ' grade ' || NVL(chg.old_grade, 'NULL') ||
                                        ' -> ' || NVL(chg.new_grade, 'NULL') ||
                                        ' status ' || NVL(chg.old_status, 'NULL') ||
                                        ' -> ' || NVL(chg.new_status, 'NULL');
                    WHEN 'D' THEN
                        v_del_count  := v_del_count + 1;
                        v_detail_txt := 'deleted (old_status=' || NVL(chg.old_status, 'NULL') ||
                                        ', old_score=' || NVL(TO_CHAR(chg.old_score), 'NULL') ||
                                        ', old_grade=' || NVL(chg.old_grade, 'NULL') || ')';
                    ELSE
                        v_detail_txt := 'unknown action ' || chg.action;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || chg.action || ' ' || v_detail_txt ||
                    ' | by ' || chg.changed_by ||
                    ' at ' || TO_CHAR(chg.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_ins_count ||
            ', Updates: ' || v_upd_count ||
            ', Deletes: ' || v_del_count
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