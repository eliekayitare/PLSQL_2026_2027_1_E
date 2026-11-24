

-- Phase 2 : core procedures

-- ===========================================
-- PROCEDURE : pr_log_action
-- Purpose : insert one row into the registrar_log
-- Params : p_action in registrar_log.action%type, p_student_id in registrar_log.student_id%type, p_course_id in registrar_log.course_id%type default null, p_details in in registrar_log.details%type DEFAULT NULL.
-- Rules : R8
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_log_action
  (p_action     in registrar_log.action%type,
   p_student_id in registrar_log.student_id%type,
   p_course_id  in registrar_log.course_id%type default NULL,
   p_details    in registrar_log.details%type default NULL) is

begin

insert into registrar_log(log_id, action, student_id, course_id, details)

values (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
end;
/


-- ===========================================
-- PROCEDURE : pr_round_score
-- Purpose : round score to the nearest o.5 
-- Params :  p_score IN OUT NUMBER
-- Rules : R5
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_round_score (p_score in out number) is

begin

  if p_score is not NULL then
    p_score := round(p_score * 2) / 2;
  end if;

end;
/

-- short test block that a variable holding 87.3 contains 87.5 after the call
set serveroutput on

declare v number := 87.3;

begin
pr_round_score(v);
dbms_output.put_line('After pr_round_score: ' || v || '  (expected 87.5)');
end;
/


-- ===========================================
-- PROCEDURE : pr_enroll_student
-- Purpose : enroll if allowed; log ENROLL / ENROLL_REJECTED
-- Params :   p_student_id in students.student_id%type, p_course_id in courses.course_id%type, p_message OUT VARCHAR2
-- Rules : R1, R2, R3, R4, R8
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_enroll_student
(p_student_id in students.student_id%type, p_course_id  in courses.course_id%type, p_message    out varchar2) is

v_check varchar2(30);
v_name  varchar2(100);
v_code  courses.course_code%TYPE;

begin
  v_check := fn_can_enroll(p_student_id, p_course_id);

if v_check = 'OK' then
    insert into enrollments(enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.NEXTVAL, p_student_id, p_course_id, sysdate, 'Active');

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrollment created');
    
    v_name := fn_student_name(p_student_id);
    
    select course_code into v_code
      from courses
      where course_id = p_course_id;
    p_message := 'Enrolled: ' || v_name || ' in ' || v_code;

else
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
    p_message := 'Rejected: ' || v_check;
end if;

end;
/


-- ===========================================
-- PROCEDURE : pr_record_score
-- Purpose : validate, round, store score+grade, log
-- Params :  p_enrollment_id in enrollments.enrollment_id%type, p_score in number, p_message OUT VARCHAR2.
-- Rules : R5, R6, R8
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_record_score
(p_enrollment_id in enrollments.enrollment_id%type, p_score in number, p_message out varchar2) is

v_score number;
v_grade varchar2(2);
v_stu   enrollments.student_id%type;
v_crs   enrollments.course_id%type;

begin
  if p_score < 0 or p_score > 100 then
    pr_log_action('SCORE_REJECTED', NULL, NULL,
      'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
    p_message := 'Rejected: score out of range';
    return;
    
  end if;
  
v_score := p_score;
  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  update enrollments set score = v_score, grade = v_grade
  where enrollment_id = p_enrollment_id;
   
 if SQL%ROWCOUNT = 0 then
    pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment not found';
    return;
 end if;

  select student_id, course_id into v_stu, v_crs
    from enrollments
    where enrollment_id = p_enrollment_id;
   
pr_log_action('SCORE', v_stu, v_crs, 'Enrollment ' || p_enrollment_id || ': score ' || v_score || ' (' || v_grade || ')');

p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';

end;
/

-- ===========================================
-- PROCEDURE : pr_recalculate_gpa
-- Purpose : apply R7, update students.gpa; log GPA_UPDATE
-- Params :  p_student_id in students.student_id%type, p_old_gpa OUT number, p_new_gpa OUT number 
-- Rules : R7, R8
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_recalculate_gpa
(p_student_id in  students.student_id%type, p_old_gpa out number, p_new_gpa out number) is
  
v_avg number;

begin
  select gpa into p_old_gpa
  from students
  where student_id = p_student_id;
   
  v_avg := fn_student_average(p_student_id);

  if v_avg is NULL then
    p_new_gpa := p_old_gpa;       
    return;
  end if;
  
p_new_gpa := round(least(v_avg / 25, 4.00), 2);

  if p_new_gpa <> p_old_gpa then
    update students set gpa = p_new_gpa
     where student_id = p_student_id;
    pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
  end if;
end;
/  