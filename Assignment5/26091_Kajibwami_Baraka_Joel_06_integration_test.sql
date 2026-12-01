set serveroutput on;

-- Prepare the Test Condition
update students
set status = 'Suspended'
where student_id = 1049;

update courses
set max_students = 3
where course_id = 115;

-- test the session summary
begin
    registrar_pkg.print_session_summary;
end;
/

-- reset session
begin
    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;
end;
/

-- test private access
declare
    v_result varchar2(50);
begin
    v_result := registrar_pkg.can_enroll(1010, 103);
end;
/

--rollback
rollback;