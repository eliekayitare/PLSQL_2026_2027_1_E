-- ============================================================================
-- File   : 05_report_pkg_audit.sql
-- Phase  : 4 - Audit Report in report_pkg
-- Author : Hirwa Imanzi Kelly | ID: 29567
-- Note   : Keep your existing Assignment 5 declarations/bodies inside
--          report_pkg and include audit_report below.
-- ============================================================================

CREATE OR REPLACE PACKAGE report_pkg IS
    -- [Keep your existing Assignment 5 procedure declarations here]

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS
    -- [Keep your existing Assignment 5 procedure bodies here]

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        -- Explicit outer cursor: distinct enrollments with audit rows since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit a
              LEFT JOIN students    s ON s.student_id = a.student_id
              LEFT JOIN courses     c ON c.course_id  = a.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        -- Parameterized inner cursor: audit rows for one enrollment in chronological order
        CURSOR c_changes(p_enrollment_id IN enrollment_audit.enrollment_id%TYPE) IS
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
               AND changed_at   >= p_since
             ORDER BY changed_at, audit_id;

        v_enr_rec  c_enrollments%ROWTYPE;
        v_inserts  PLS_INTEGER := 0;
        v_updates  PLS_INTEGER := 0;
        v_deletes  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enr_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id ||
                ' | ' || NVL(v_enr_rec.student_name, 'Unknown Student') ||
                ' | ' || NVL(v_enr_rec.course_code, 'Unknown Course')
            );

            FOR chg IN c_changes(v_enr_rec.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '  ' || chg.action ||
                    ' | status ' || NVL(chg.old_status, 'NULL') || ' -> ' || NVL(chg.new_status, 'NULL') ||
                    ' | score '  || NVL(TO_CHAR(chg.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(chg.new_score), 'NULL') ||
                    ' | grade '  || NVL(chg.old_grade, 'NULL') || ' -> ' || NVL(chg.new_grade, 'NULL') ||
                    ' | by '     || chg.changed_by ||
                    ' at '       || TO_CHAR(chg.changed_at, 'HH24:MI:SS')
                );

                CASE chg.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Summary: Inserts = ' || v_inserts ||
            ', Updates = ' || v_updates ||
            ', Deletes = ' || v_deletes
        );
    END audit_report;
END report_pkg;
/

set serveroutput on
declare
    v_count number;
    v_text  varchar2(100);

    procedure expect_error (p_test in varchar2, p_expected in pls_integer, p_sql in varchar2)
    is
    begin
        execute immediate p_sql;
        dbms_output.put_line(rpad(p_test, 34) || 'FAIL (no error was raised)');
    exception
        when others then
            dbms_output.put_line(rpad(p_test, 34) ||
                case when sqlcode = p_expected then 'PASS' else 'FAIL' end || ' (SQLCODE ' || sqlcode || ')');
    end expect_error;
begin
    -- R7: one insert, one update and one delete of the same enrollment
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, 1010, 103, null, null);
    update enrollments set score = 87.3 where student_id = 1010 and course_id = 103;
    delete from enrollments where student_id = 1010 and course_id = 103;

    for r in (select action, count(*) as cnt
              from   enrollment_audit
              group by action
              order by action) loop
        dbms_output.put_line('audit ' || r.action || ' = ' || r.cnt);
    end loop;
    for r in (select * from enrollment_audit order by audit_id) loop
        dbms_output.put_line(r.action || ' | status ' || nvl(r.old_status, '-') || ' -> ' || nvl(r.new_status, '-') ||
            ' | score ' || nvl(to_char(r.old_score), '-') || ' -> ' || nvl(to_char(r.new_score), '-') ||
            ' | grade ' || nvl(r.old_grade, '-') || ' -> ' || nvl(r.new_grade, '-'));
    end loop;

    -- R8: suspending an Active student drops the enrollments (the trigger prints the count)
    update students set status = 'Suspended' where student_id = 1049;
    select status into v_text from enrollments where student_id = 1049 and course_id = 104;
    dbms_output.put_line('1049 in course 104 is now: ' || v_text);

    -- R4: a fourth Active enrollment in a course with 3 seats is rejected and undone
    update courses set max_students = 3 where course_id = 115;
    expect_error('R4 course 115 over capacity', trg_support_pkg.c_err_course_full,
        q'[insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1020, 115)]');
    select count(*) into v_count from enrollments where student_id = 1020 and course_id = 115;
    dbms_output.put_line('1020 in course 115 after the rejected insert: ' || v_count || ' row(s)');

    -- R10: maintenance mode on blocks the change, off allows it again
    trg_support_pkg.set_maintenance_mode(true);
    expect_error('R10 maintenance mode on', trg_support_pkg.c_err_maintenance_mode,
        q'[delete from enrollments where enrollment_id = 75]');
    trg_support_pkg.set_maintenance_mode(false);
    update enrollments set status = status where enrollment_id = 75;
    dbms_output.put_line('R10 maintenance mode off: update allowed');

    rollback;
end;
/

select count(*) as enrollments_now from enrollments;
select count(*) as audit_rows_now  from enrollment_audit;
select status       from students where student_id = 1049;
select max_students from courses  where course_id  = 115;
    
select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
order by table_name, trigger_name;    
    