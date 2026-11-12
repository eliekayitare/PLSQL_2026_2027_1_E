--Registration day integration test

-- step 1: prepare registration day test data

update students
set status = 'Suspended'
where student_id = 1049;

update courses
set max_students = 3
where course_id = 115;

-- step 2: test the seven enrollment requests
set serveroutput on;

declare
    v_message varchar2(200);
begin
    for rec in (
        select 1010 as student_id, 103 as course_id from dual
        union all
        select 1001, 101 from dual
        union all
        select 1016, 110 from dual
        union all
        select 1049, 104 from dual
        union all
        select 1020, 115 from dual
        union all
        select 9999, 101 from dual
        union all
        select 1030, 999 from dual
    )
    loop
        pr_enroll_student(
            rec.student_id,
            rec.course_id,
            v_message
        );
        dbms_output.put_line(v_message);
    end loop;
end;
/

-- find the new enrollment for student 1010

select enrollment_id, student_id, course_id, score, grade
from enrollments
where student_id = 1010
  and course_id = 103;

  -- step 3: test score recording

set serveroutput on;

declare
    v_message varchar2(200);
begin
    -- test 1: valid score for Jack
    pr_record_score(81, 87.3, v_message);
    dbms_output.put_line(v_message);

    -- test 2: valid score for enrollment 3
    pr_record_score(3, 91.2, v_message);
    dbms_output.put_line(v_message);

    -- test 3: invalid score above 100
    pr_record_score(5, 105, v_message);
    dbms_output.put_line(v_message);

    -- test 4: nonexistent enrollment
    pr_record_score(9999, 80, v_message);
    dbms_output.put_line(v_message);
end;
/

-- step 4: recalculate student gpas

set serveroutput on;

declare
    v_old_gpa number;
    v_new_gpa number;
begin
    -- recalculate gpa for student 1001
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    dbms_output.put_line(
        'Student 1001: Old GPA = ' || v_old_gpa ||
        ', New GPA = ' || v_new_gpa
    );
    -- recalculate gpa for student 1010
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    dbms_output.put_line(
        'Student 1010: Old GPA = ' || v_old_gpa ||
        ', New GPA = ' || v_new_gpa
    );
end;
/

-- step 5: generate computer science report

set serveroutput on;

begin
    pr_course_report('Computer Science');
end;
/

-- step 6.1: verify registrar log counts

select
    action,
    count(*) as total_actions
from registrar_log
group by action
order by action;

-- step 6.2: verify assignment functions and procedures

select object_name, object_type, status
from user_objects
where object_name like 'FN\_%' escape '\'
   or object_name like 'PR\_%' escape '\'
order by object_type, object_name;

-- step 7: clean up test changes
rollback;
