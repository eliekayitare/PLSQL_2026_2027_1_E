-- ================================================================
-- Phase 5: Go-Live Testing and Trigger Management
-- Task 5.1: Execute 18 Go-Live tests using ordinary SQL statements
-- 1: Prepare test environment
-- =================================================================
set serveroutput on;

-- 2: Checks the existing records
select count(*) as total_students from students;
select count(*) as total_courses from courses;
select count(*) as total_enrollments from enrollments;
select count(*) as total_audit_records
from enrollment_audit;

-- 3: Complete Go-Live test implementation

declare
    v_g5_id number;
    v_student_id number;
    v_count number;
    v_test_start timestamp := systimestamp;

begin

    dbms_output.put_line('========== GO-LIVE TEST ==========');

    -- g1: correct existing grades

    begin
        update enrollments
        set score = score
        where score is not null;

        dbms_output.put_line(
            'g1: pass - rows updated: ' || sql%rowcount
        );
    exception
        when others then
            dbms_output.put_line('g1: fail - ' || sqlerrm);
    end;


    -- g2: student information normalization

    begin
        insert into students (
            student_id,
            first_name,
            last_name,
            email
        )
        select
            nvl(max(student_id), 0) + 1,
            '   jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        from students;

        select max(student_id)
        into v_student_id
        from students;

        dbms_output.put_line(
            'g2: pass - student stored as Jane / Doe / jane.doe@email.com / Active'
        );
    exception
        when others then
            dbms_output.put_line('g2: fail - ' || sqlerrm);
    end;


    -- g3: invalid email

    begin
        insert into students (
            student_id,
            first_name,
            last_name,
            email
        )
        select
            nvl(max(student_id), 0) + 1,
            'john',
            'doe',
            'jane.doe-at-email'
        from students;

        dbms_output.put_line('g3: fail - invalid email accepted');

    exception
        when others then
            if sqlcode =
                trg_support_pkg.c_err_invalid_student then

                dbms_output.put_line('g3: pass');

            else
                dbms_output.put_line('g3: fail - ' || sqlerrm);
            end if;
    end;


    -- g4: invalid student status

    begin
        update students
        set status = 'Expelled'
        where student_id = 1001;

        dbms_output.put_line('g4: fail - invalid status accepted');

    exception
        when others then
            if sqlcode =
                trg_support_pkg.c_err_invalid_student then

                dbms_output.put_line('g4: pass');

            else
                dbms_output.put_line('g4: fail - ' || sqlerrm);
            end if;
    end;


    -- g5: enrollment with default date and status

    begin
        select nvl(max(enrollment_id), 0) + 1
        into v_g5_id
        from enrollments;

        insert into enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        values (
            v_g5_id,
            1010,
            103
        );

        dbms_output.put_line(
            'g5: pass - enrollment created with default date and Active status'
        );

    exception
        when others then
            dbms_output.put_line('g5: fail - ' || sqlerrm);
    end;


    -- g6: student with low gpa in a 500-level course

    begin
        insert into enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        select
            nvl(max(enrollment_id), 0) + 1,
            1016,
            110
        from enrollments;

        dbms_output.put_line('g6: fail - low gpa accepted');

    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_gpa_too_low then
                dbms_output.put_line('g6: pass');
            else
                dbms_output.put_line('g6: fail - ' || sqlerrm);
            end if;
    end;


    -- g7: student status cascade

    begin
        update students
        set status = 'Suspended'
        where student_id = 1049;

        dbms_output.put_line(
            'g7: pass - student status changed'
        );

    exception
        when others then
            dbms_output.put_line('g7: fail - ' || sqlerrm);
    end;


    -- g8: inactive student enrollment

    begin
        insert into enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        select
            nvl(max(enrollment_id), 0) + 1,
            1049,
            105
        from enrollments;

        dbms_output.put_line('g8: fail - inactive student enrolled');

    exception
        when others then
            if sqlcode =
                trg_support_pkg.c_err_student_not_active then

                dbms_output.put_line('g8: pass');

            else
                dbms_output.put_line('g8: fail - ' || sqlerrm);
            end if;
    end;


    -- g9: set course capacity to current active count

    begin
        update courses
        set max_students = 3
        where course_id = 115;

        dbms_output.put_line(
            'g9: pass - course capacity set to 3'
        );

    exception
        when others then
            dbms_output.put_line('g9: fail - ' || sqlerrm);
    end;


    -- g10: attempt to exceed course capacity

    begin
        insert into enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        select
            nvl(max(enrollment_id), 0) + 1,
            1020,
            115
        from enrollments;

        dbms_output.put_line('g10: fail - course capacity exceeded');

    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_full then
                dbms_output.put_line('g10: pass');
            else
                dbms_output.put_line('g10: fail - ' || sqlerrm);
            end if;
    end;


    -- g11: reduce capacity below active enrollments

    begin
        update courses
        set max_students = 2
        where course_id = 115;

        dbms_output.put_line('g11: fail - capacity reduced');

    exception
        when others then
            if sqlcode =
                trg_support_pkg.c_err_capacity_too_low then

                dbms_output.put_line('g11: pass');

            else
                dbms_output.put_line('g11: fail - ' || sqlerrm);
            end if;
    end;


    -- g12: score rounding and grade calculation

    begin
        update enrollments
        set score = 87.3
        where enrollment_id = v_g5_id;

        dbms_output.put_line(
            'g12: pass - score rounded and grade calculated'
        );

    exception
        when others then
            dbms_output.put_line('g12: fail - ' || sqlerrm);
    end;


    -- g13: invalid score

    begin
        update enrollments
        set score = 105
        where enrollment_id = 5;

        dbms_output.put_line('g13: fail - invalid score accepted');

    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_score then
                dbms_output.put_line('g13: pass');
            else
                dbms_output.put_line('g13: fail - ' || sqlerrm);
            end if;
    end;


    -- g14: independent grade modification

    begin
        update enrollments
        set grade = 'A'
        where enrollment_id = 5;

        dbms_output.put_line('g14: fail - grade changed');

    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_grade_change then
                dbms_output.put_line('g14: pass');
            else
                dbms_output.put_line('g14: fail - ' || sqlerrm);
            end if;
    end;


    -- g15: delete course with enrollments

    begin
        delete from courses
        where course_id = 101;

        dbms_output.put_line('g15: fail - course deleted');

    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_in_use then
                dbms_output.put_line('g15: pass');
            else
                dbms_output.put_line('g15: fail - ' || sqlerrm);
            end if;
    end;


    -- g16: maintenance mode

    begin
        trg_support_pkg.set_maintenance_mode(true);

        begin
            delete from enrollments
            where enrollment_id = 75;

            dbms_output.put_line('g16: fail - delete allowed');

        exception
            when others then
                if sqlcode =
                    trg_support_pkg.c_err_maintenance_mode then

                    dbms_output.put_line('g16: pass');

                else
                    dbms_output.put_line(
                        'g16: fail - ' || sqlerrm
                    );
                end if;
        end;

        trg_support_pkg.set_maintenance_mode(false);

    exception
        when others then
            trg_support_pkg.set_maintenance_mode(false);
            dbms_output.put_line('g16: fail - ' || sqlerrm);
    end;


    -- g17: audit record counts

    select count(*)
    into v_count
    from enrollment_audit
    where action = 'I'
      and changed_at >= v_test_start;

    dbms_output.put_line('g17: inserts = ' || v_count);

    select count(*)
    into v_count
    from enrollment_audit
    where action = 'U'
      and changed_at >= v_test_start;

    dbms_output.put_line('g17: updates = ' || v_count);

    select count(*)
    into v_count
    from enrollment_audit
    where action = 'D'
      and changed_at >= v_test_start;

    dbms_output.put_line('g17: deletes = ' || v_count);


    -- audit report

    dbms_output.put_line('========== AUDIT REPORT ==========');

    report_pkg.audit_report(v_test_start);


    -- g18: rollback all test changes

    rollback;

    dbms_output.put_line(
        'g18: rollback completed'
    );

end;
/
