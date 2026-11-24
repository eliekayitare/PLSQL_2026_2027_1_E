--Phase 4: Registration Day Integration Test

-- ============================================
-- PROCEDURE: pr_course_report
-- Purpose : explicit outer + parameterized inner cursor report
-- Params  : p_department IN varchar2 DEFAULT NULL (NULL = all)
-- Rules   : R3, R6
-- ============================================

--step1 : test conditions
set serveroutput on

update students set status = 'Suspended' 
where student_id = 1049;

update courses  set max_students = 3       
where course_id  = 115;

--step2 : enrollment requests

set serveroutput on
declare
  v_msg varchar2(400);
begin
  for r in (
    select 1010 student_id, 103 course_id from dual union all
    select 1001, 101 from dual union all
    select 1016, 110 from dual union all
    select 1049, 104 from dual union all
    select 1020, 115 from dual union all
    select 9999, 101 from dual union all
    select 1030, 999 from dual) 
loop
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    dbms_output.put_line('Req('||r.student_id||','||r.course_id||'): '||v_msg);
end loop;
end;
/
--step3 : scores

set serveroutput on
declare
  v_msg varchar2(400);
  v_enr enrollments.enrollment_id%type;
  v_enr3 enrollments.enrollment_id%type;
begin
  select enrollment_id into v_enr
  from enrollments
  where student_id = 1010 and course_id  = 103 and score is NULL;

select min(enrollment_id) into v_enr3 
from enrollments 
where score is NULL;

pr_record_score(v_enr, 87.3, v_msg); dbms_output.put_line('T8  -> '||v_msg);
pr_record_score(v_enr3, 91.2, v_msg); dbms_output.put_line('T9  -> '||v_msg);
pr_record_score(5, 105, v_msg); dbms_output.put_line('T10 -> '||v_msg);
pr_record_score(9999, 80, v_msg); dbms_output.put_line('T11 -> '||v_msg);
end;
/   
--step4 : GPA

set serveroutput on
declare
  v_old number;
  v_new number;
begin
pr_recalculate_gpa(1001, v_old, v_new);
dbms_output.put_line('T12 student 1001: '||v_old||' -> '||v_new);
pr_recalculate_gpa(1010, v_old, v_new);
dbms_output.put_line('T13 student 1010: '||v_old||' -> '||v_new);
end;
/

--step5 : Report

set serveroutput on
begin pr_course_report('Computer Science'); 
end;
/

--step6 : verification 

set serveroutput on
select action, count(*) as rows_count
from registrar_log
group by action
order by action;

select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION','PROCEDURE') and object_name in ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE','FN_CAN_ENROLL',
                       'PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT', 'PR_RECORD_SCORE','PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
 order by object_name;
 
--step7 : clean up

set serveroutput on
rollback;

select count(*) as enrollment_count 
from enrollments;

select count(*) as log_rows         
from registrar_log; 
