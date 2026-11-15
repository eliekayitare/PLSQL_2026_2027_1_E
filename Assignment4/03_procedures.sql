-- ===========================================
-- Phase 2: Core Procedures
-- Author: Linda Rabia | ID: 29731
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : inserts a log record for any action
-- Params : p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
-- Returns : None
-- Rules : R8
-- ===========================================
create or replace procedure pr_log_action (p_action in varchar2, p_student_id in number, p_course_id in number default null, p_details in varchar2 default null) is
begin
 insert into registrar_log (log_id, action, student_id, course_id, details)
 values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
end;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Returns : None
-- Rules : R5
-- ===========================================
create or replace procedure pr_round_score (p_score in out number) is
begin
 if p_score is not null then p_score := round(p_score * 2) / 2; end if;
end;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : attempts to enroll a student in a course and logs the result
-- Params : p_student_id IN, p_course_id IN, p_message OUT VARCHAR2
-- Returns : None
-- Rules : R1, R2, R3, R4, R8
-- ===========================================
create or replace procedure pr_enroll_student (p_student_id in students.student_id%type, p_course_id in courses.course_id%type, p_message out varchar2) is
 v_check varchar2(50);
 v_name students.first_name%type;
 v_code courses.course_code%type;
 v_new_id number;
begin
 v_check := fn_can_enroll(p_student_id, p_course_id);
 if v_check = 'OK' then
  select nvl(max(enrollment_id), 0) + 1 into v_new_id from enrollments;
  insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status) values (v_new_id, p_student_id, p_course_id, sysdate, 'Active');
  v_name := fn_student_name(p_student_id);
  select course_code into v_code from courses where course_id = p_course_id;
  p_message := 'Enrolled: ' || v_name || ' in ' || v_code;
  pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
 else
  p_message := 'Rejected: ' || v_check;
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
 end if;
end;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : records a score, calculates the grade, and updates GPA logic
-- Params : p_enrollment_id IN, p_score IN, p_message OUT VARCHAR2
-- Returns : None
-- Rules : R5, R6, R8
-- ===========================================
create or replace procedure pr_record_score (p_enrollment_id in enrollments.enrollment_id%type, p_score in number, p_message out varchar2) is
 v_old_score enrollments.score%type;
 v_round_score number;
 v_grade enrollments.grade%type;
 v_student_id enrollments.student_id%type;
begin
 if p_score < 0 or p_score > 100 then
  p_message := 'Rejected: Score out of bounds';
  begin 
   select student_id into v_student_id from enrollments where enrollment_id = p_enrollment_id; 
  exception 
   when no_data_found then v_student_id := null; 
  end;
  pr_log_action('SCORE_REJECTED', v_student_id, null, p_message);
  return;
 end if;
 begin
  select score, student_id into v_old_score, v_student_id from enrollments where enrollment_id = p_enrollment_id;
 exception
  when no_data_found then
   p_message := 'Rejected: Enrollment not found';
   pr_log_action('SCORE_REJECTED', null, null, p_message);
   return;
 end;
 v_round_score := p_score;
 pr_round_score(v_round_score);
 v_grade := fn_letter_grade(v_round_score);
 update enrollments set score = v_round_score, grade = v_grade where enrollment_id = p_enrollment_id;
 if sql%rowcount > 0 then
  p_message := 'Score saved: ' || v_round_score || ' (' || v_grade || ')';
  pr_log_action('SCORE', v_student_id, null, 'Old: ' || nvl(to_char(v_old_score), 'null') || ', New: ' || v_round_score);
 else
  p_message := 'Rejected: Enrollment not found';
  pr_log_action('SCORE_REJECTED', v_student_id, null, p_message);
 end if;
end;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates student GPA based on current scores
-- Params : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Returns : None
-- Rules : R7, R8
-- ===========================================
create or replace procedure pr_recalculate_gpa (p_student_id in students.student_id%type, p_old_gpa out students.gpa%type, p_new_gpa out students.gpa%type) is
 v_avg number;
 v_graded number;
begin
 select gpa into p_old_gpa from students where student_id = p_student_id;
 p_new_gpa := p_old_gpa; 
 select count(*) into v_graded from enrollments where student_id = p_student_id and score is not null;
 if v_graded > 0 then
  v_avg := fn_student_average(p_student_id);
  p_new_gpa := least(round(v_avg / 25, 2), 4.00);
  if p_new_gpa != p_old_gpa then
   update students set gpa = p_new_gpa where student_id = p_student_id;
   pr_log_action('GPA_UPDATE', p_student_id, null, 'Old: ' || p_old_gpa || ', New: ' || p_new_gpa);
  end if;
 end if;
end;
/