phase 5.1  Go-Live Test and Trigger Management

set serveroutput on;

declare
v_enr_id number;
v_count number;
v_grade varchar2(2);
v_score number;
v_max_id number;
v_dummy number;

begin
    dbms_output.put_line('       LIVE TEST  ');

    -- Get the current max ID to generate unique IDs safely for G5
    select nvl(max(enrollment_id), 0) into v_max_id 
    from enrollments;

    -- G1
    update enrollments set score = score where score is not null;
    dbms_output.put_line('G1: PASS - ' || sql%rowcount || ' rows updated.');

    -- G2
    insert into students (student_id, first_name, last_name, email, status)
    values (9999, ' jane ', ' DOE ', 'Jane.Doe@Email.com', null);
    
    declare
        v_fname students.first_name%type;
        v_lname students.last_name%type;
        v_email students.email%type;
        v_status students.status%type;
    begin
        select first_name, last_name, email, status
        into v_fname, v_lname, v_email, v_status
        from students 
        where student_id = 9999;
        dbms_output.put_line('G2: Stored as -> First: "' || v_fname || '", Last: "' || v_lname || '", Email: "' || v_email || '", Status: "' || v_status || '"');
    end;

    -- G3
    begin
        insert into students (student_id, first_name, last_name, email) 
        values (9998, 'test', 'test', 'jane.doe-at-email');
        dbms_output.put_line('G3: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_invalid_student then 
        dbms_output.put_line('G3: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G3: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G4
    begin
        update students set status = 'Expelled' where student_id = 1001;
        dbms_output.put_line('G4: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_invalid_student then 
        dbms_output.put_line('G4: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G4: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G5
    v_max_id := v_max_id + 1;
    v_enr_id := v_max_id;
    
    insert into enrollments (enrollment_id, student_id, course_id) 
    values (v_enr_id, 1010, 103);
    
    -- Added to prove what is stored, using TRUNC for the DATE fix
    declare
        v_date enrollments.enrollment_date%type;
        v_status enrollments.status%type;
    begin
        select enrollment_date, status into v_date, v_status
        from enrollments 
        where enrollment_id = v_enr_id;
        dbms_output.put_line('G5: Inserted ID ' || v_enr_id || ' -> Date: ' || to_char(v_date, 'DD-MON-YYYY') || ', Status: ' || v_status);
    end;

    -- G6
    begin
        v_max_id := v_max_id + 1;
        v_enr_id := v_max_id;
        insert into enrollments (enrollment_id, student_id, course_id) 
        values (v_enr_id, 1016, 110); 
        dbms_output.put_line('G6: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_gpa_too_low then 
        dbms_output.put_line('G6: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G6: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G7
    update students set status = 'Suspended' where student_id = 1049;
    
    select count(*) into v_count 
    from enrollments 
    where student_id = 1049 and status = 'Dropped';
    dbms_output.put_line('G7: ' || v_count || ' enrollment(s) set to Dropped for student 1049.');

    -- G8
    begin
        v_max_id := v_max_id + 1;
        v_enr_id := v_max_id;
        insert into enrollments (enrollment_id, student_id, course_id) 
        values (v_enr_id, 1049, 105);
        dbms_output.put_line('G8: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_student_not_active then 
        dbms_output.put_line('G8: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G8: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G9
    update courses set max_students = 3 where course_id = 115;
    dbms_output.put_line('G9: PASS (Allowed)');

    -- G10
    begin
        v_max_id := v_max_id + 1;
        v_enr_id := v_max_id;
        insert into enrollments (enrollment_id, student_id, course_id) 
        values (v_enr_id, 1020, 115);
        dbms_output.put_line('G10: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_course_full then 
        dbms_output.put_line('G10: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G10: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G11
    begin
        update courses set max_students = 2 where course_id = 115;
        dbms_output.put_line('G11: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_capacity_too_low then 
        dbms_output.put_line('G11: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G11: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G12
    select max(enrollment_id) into v_enr_id 
    from enrollments 
    where student_id = 1010 and course_id = 103;
    
    update enrollments set score = 87.3 where enrollment_id = v_enr_id;
    
    declare
        v_score_val enrollments.score%type;
        v_grade_val enrollments.grade%type;
    begin
        select score, grade into v_score_val, v_grade_val 
        from enrollments 
        where enrollment_id = v_enr_id;
        dbms_output.put_line('G12: Stored as -> Score: ' || v_score_val || ', Grade: ' || v_grade_val);
    end;

    -- G13
    declare
        v_test_id number;
    begin
        select min(enrollment_id) into v_test_id 
        from enrollments 
        where score is not null;
        
        update enrollments set score = 105 where enrollment_id = v_test_id;
        dbms_output.put_line('G13: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_invalid_score then 
        dbms_output.put_line('G13: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G13: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G14
    declare
        v_test_id number;
    begin
        select min(enrollment_id) into v_test_id 
        from enrollments 
        where score is not null;
        
        update enrollments set grade = 'A' where enrollment_id = v_test_id;
        dbms_output.put_line('G14: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_grade_change then 
        dbms_output.put_line('G14: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G14: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G15
    begin
        delete from courses where course_id = 101;
        dbms_output.put_line('G15: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_course_in_use then 
        dbms_output.put_line('G15: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G15: FAIL ' || sqlerrm); 
        end if;
    end;

    -- G16
    trg_support_pkg.set_maintenance_mode(true);
    begin
        select min(enrollment_id) into v_dummy from enrollments;
        delete from enrollments where enrollment_id = v_dummy;
        dbms_output.put_line('G16: FAIL (No error)');
        
    exception when others then
        if sqlcode = trg_support_pkg.c_err_maintenance_mode then 
        dbms_output.put_line('G16: PASS -> Trigger raised: ' || sqlerrm);
        else 
        dbms_output.put_line('G16: FAIL ' || sqlerrm); 
        end if;
    end;
    trg_support_pkg.set_maintenance_mode(false);

    -- G17
    select count(case when action='I' then 1 end), count(case when action='U' then 1 end), count(case when action='D' then 1 end) into v_count, v_dummy, v_score -- reusing variables for brevity
    from enrollment_audit;
    dbms_output.put_line('G17: Audit Table counts -> I=' || v_count || ' U=' || v_dummy || ' D=' || v_score);

    dbms_output.put_line('--- GO-LIVE TESTS COMPLETE ---');
end;
/

-- Run the audit report
exec report_pkg.audit_report;

-- rollack
rollback;

-- G18
declare
    v_enr_count number;
    v_stu_count number;
    v_aud_count number;
    v_115_max number;
begin
    select count(*) into v_enr_count 
    from enrollments;
    
    select count(*) into v_stu_count 
    from students;
    
    select count(*) into v_aud_count 
    from enrollment_audit;
    
    select max_students into v_115_max 
    from courses 
    where course_id = 115;
    
    dbms_output.put_line('G18: Enrollments=' || v_enr_count);
    dbms_output.put_line('G18: Students=' || v_stu_count);
    dbms_output.put_line('G18: Course 115 max_students=' || v_115_max);
    dbms_output.put_line('G18: Audit rows=' || v_aud_count);
end;
/

