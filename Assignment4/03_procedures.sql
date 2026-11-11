-- =========================================
-- PROCEDURE: pr_log_action
-- Purpose: Helper procedure to log actions to the REGISTRAR_LOG table
-- Params: p_action IN, p_student_id IN, p_course_id IN, p_details IN
-- Rules: None
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_log_action(
 p_action in varchar2,
 p_student_id in number,
 p_course_id in number,
 p_details in varchar2
) is
begin
 insert into registrar_log (log_id, action, student_id, course_id, details)
 values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
end;
/

-- =========================================
-- PROCEDURE: pr_enroll_student
-- Purpose: Enroll a student in a course, enforcing R1, R2, R3, R4
-- Params: p_student_id IN, p_course_id IN, p_message OUT
-- Rules: R1, R2, R3, R4
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_enroll_student(
 p_student_id in students.student_id%type,
 p_course_id in courses.course_id%type,
 p_message out varchar2
) is
 v_status students.status%type;
 v_gpa students.gpa%type;
 v_min_gpa courses.min_gpa%type;
 v_seats number;
 v_count number;
begin
 -- Check if student exists
 begin
  select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
 exception
  when no_data_found then
   p_message := 'Rejected: STUDENT NOT FOUND';
   pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
   return;
 end;

 -- Check if course exists and get min_gpa
 begin
  select min_gpa into v_min_gpa from courses where course_id = p_course_id;
 exception
  when no_data_found then
   p_message := 'Rejected: COURSE NOT FOUND';
   pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
   return;
 end;

 -- R1: Active status
 if v_status != 'Active' then
  p_message := 'Rejected: STUDENT NOT ACTIVE';
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
  return;
 end if;

 -- R2: Already enrolled
 select count(*) into v_count from enrollments where student_id = p_student_id and course_id = p_course_id;
 if v_count > 0 then
  p_message := 'Rejected: ALREADY ENROLLED';
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
  return;
 end if;

 -- R3: Course capacity
 v_seats := fn_seats_left(p_course_id);
 if v_seats <= 0 then
  p_message := 'Rejected: COURSE FULL';
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
  return;
 end if;

 -- R4: GPA requirement
 if v_min_gpa is not null and v_gpa < v_min_gpa then
  p_message := 'Rejected: GPA TOO LOW';
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
  return;
 end if;

 -- Success
 insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
 values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, 'Active');
 
 p_message := 'Enrolled';
 pr_log_action('ENROLL', p_student_id, p_course_id, p_message);

exception
 when dup_val_on_index then
  p_message := 'Rejected: ALREADY ENROLLED';
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
 when others then
  p_message := 'Error: ' || sqlerrm;
  pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
end;
/

-- =========================================
-- PROCEDURE: pr_record_score
-- Purpose: Record a score for an enrollment, enforcing R6, R7, R8
-- Params: p_enrollment_id IN, p_score IN, p_message OUT
-- Rules: R6, R7, R8
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_record_score(
 p_enrollment_id in enrollments.enrollment_id%type,
 p_score in number,
 p_message out varchar2
) is
 v_student_id students.student_id%type;
 v_new_gpa number;
begin
 -- Check if enrollment exists
 begin
  select student_id into v_student_id from enrollments where enrollment_id = p_enrollment_id;
 exception
  when no_data_found then
   p_message := 'Rejected: enrollment not found';
   pr_log_action('SCORE_REJECTED', null, null, p_message);
   return;
 end;

 -- R6: Score between 0 and 100
 if p_score < 0 or p_score > 100 then
  p_message := 'Rejected, score unchanged';
  pr_log_action('SCORE_REJECTED', v_student_id, null, p_message);
  return;
 end if;

 -- Update score
 update enrollments set score = p_score where enrollment_id = p_enrollment_id;
 
 p_message := 'Score saved: ' || p_score || ' (' || fn_letter_grade(p_score) || ')';
 pr_log_action('SCORE', v_student_id, null, p_message);

 -- R7: Recalculate GPA
 v_new_gpa := fn_calc_gpa(v_student_id);
 update students set gpa = v_new_gpa where student_id = v_student_id;
 
 pr_log_action('GPA_UPDATE', v_student_id, null, 'GPA updated to ' || v_new_gpa);

exception
 when others then
  p_message := 'Error: ' || sqlerrm;
  pr_log_action('SCORE_REJECTED', null, null, p_message);
end;
/

-- =========================================
-- PROCEDURE: pr_refresh_gpa
-- Purpose: Recalculates GPA for a student
-- Params: p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules: R7
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_refresh_gpa(
 p_student_id in students.student_id%type,
 p_old_gpa out number,
 p_new_gpa out number
) is
begin
 select gpa into p_old_gpa from students where student_id = p_student_id;
 
 p_new_gpa := fn_calc_gpa(p_student_id);
 
 update students set gpa = p_new_gpa where student_id = p_student_id;
 
 pr_log_action('GPA_UPDATE', p_student_id, null, 'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa);
exception
 when no_data_found then
  p_old_gpa := null;
  p_new_gpa := null;
end;
/