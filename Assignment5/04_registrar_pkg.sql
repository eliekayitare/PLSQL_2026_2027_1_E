-- =========================================
-- PACKAGE: registrar_pkg
-- Purpose: Enrollment, scores and GPA (R1-R9)
-- Public: enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session
-- Author: Ikaze Regis | ID: 28757
-- =========================================
create or replace package registrar_pkg is
 -- 1. Enroll by course ID
 procedure enroll_student(
  p_student_id in number,
  p_course_id in number,
  p_message out varchar2
 );

 -- 2. Enroll by course Code
 procedure enroll_student(
  p_student_id in number,
  p_course_code in varchar2,
  p_message out varchar2
 );

 -- 3. Record a score
 procedure record_score(
  p_enrollment_id in number,
  p_score in number,
  p_message out varchar2
 );

 -- 4. Recalculate GPA
 procedure recalculate_gpa(
  p_student_id in number,
  p_old_gpa out number,
  p_new_gpa out number
 );

 -- 5. Print session summary
 procedure print_session_summary;

 -- 6. Reset session counters
 procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg is
 -- Private session state variables
 v_session_start timestamp;
 v_current_semester varchar2(20);
 v_enrolled_count number := 0;
 v_rejected_count number := 0;
 v_scores_saved number := 0;
 v_scores_rejected number := 0;
 v_gpas_updated number := 0;

 -- Private function: check enrollment rules
 function can_enroll(p_student_id number, p_course_id number) return varchar2 is
  v_status students.status%type;
  v_gpa students.gpa%type;
  v_seats number;
  v_count number;
  v_course_code courses.course_code%type;
 begin
  -- Check if student exists
  begin
   select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
  exception
   when no_data_found then return 'STUDENT NOT FOUND';
  end;

  -- Check if course exists
  begin
   select course_code into v_course_code from courses where course_id = p_course_id;
  exception
   when no_data_found then return 'COURSE NOT FOUND';
  end;

  -- R1: Active status
  if v_status != reg_constants_pkg.c_status_active then
   return 'STUDENT NOT ACTIVE';
  end if;

  -- R2: Already enrolled
  select count(*) into v_count from enrollments where student_id = p_student_id and course_id = p_course_id;
  if v_count > 0 then
   return 'ALREADY ENROLLED';
  end if;

  -- R3: Course capacity
  v_seats := reg_util_pkg.seats_left(p_course_id);
  if v_seats <= 0 then
   return 'COURSE FULL';
  end if;

  -- R4: 500-level GPA requirement
  if v_course_code like 'CS5%' then
   if v_gpa < reg_constants_pkg.c_gpa_500_min then
    return 'GPA TOO LOW';
   end if;
  end if;

  return 'OK';
 end can_enroll;

 -- Private procedure: log actions
 procedure log_action(p_action varchar2, p_student_id number, p_course_id number, p_details varchar2) is
 begin
  insert into registrar_log (log_id, action, student_id, course_id, details)
  values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
 end log_action;

 -- 1. Enroll by ID (Public)
 procedure enroll_student(
  p_student_id in number,
  p_course_id in number,
  p_message out varchar2
 ) is
  v_check varchar2(50);
  v_student_name varchar2(100);
  v_course_code varchar2(10);
 begin
  v_check := can_enroll(p_student_id, p_course_id);
  
  if v_check = 'OK' then
   insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
   values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, reg_constants_pkg.c_status_active);
   
   -- Get details for message
   select course_code into v_course_code from courses where course_id = p_course_id;
   v_student_name := reg_util_pkg.student_name(p_student_id);
   
   p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || v_current_semester || ')';
   v_enrolled_count := v_enrolled_count + 1;
   log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
  else
   p_message := 'Rejected: ' || v_check;
   v_rejected_count := v_rejected_count + 1;
   log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, p_course_id, p_message);
  end if;
 end enroll_student;

 -- 2. Enroll by Code (Public)
 procedure enroll_student(
  p_student_id in number,
  p_course_code in varchar2,
  p_message out varchar2
 ) is
  v_course_id courses.course_id%type;
 begin
  begin
   select course_id into v_course_id from courses where upper(course_code) = upper(p_course_code);
  exception
   when no_data_found then
    p_message := 'Rejected: COURSE NOT FOUND';
    v_rejected_count := v_rejected_count + 1;
    log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, null, p_message);
    return;
  end;
  
  -- Call the ID version to avoid duplicating logic
  enroll_student(p_student_id, v_course_id, p_message);
 end enroll_student;

 -- 3. Record Score (Public)
 procedure record_score(
  p_enrollment_id in number,
  p_score in number,
  p_message out varchar2
 ) is
  v_student_id students.student_id%type;
  v_new_gpa number;
  v_old_gpa number;
  v_rounded_score number;
  v_grade varchar2(2);
 begin
  begin
   select student_id into v_student_id from enrollments where enrollment_id = p_enrollment_id;
  exception
   when no_data_found then
    p_message := 'Rejected: enrollment not found';
    v_scores_rejected := v_scores_rejected + 1;
    log_action(reg_constants_pkg.c_log_score_rej, null, null, p_message);
    return;
  end;

  if p_score < reg_constants_pkg.c_score_min or p_score > reg_constants_pkg.c_score_max then
   p_message := 'Rejected, score unchanged';
   v_scores_rejected := v_scores_rejected + 1;
   log_action(reg_constants_pkg.c_log_score_rej, v_student_id, null, p_message);
   return;
  end if;

  v_rounded_score := reg_util_pkg.round_score(p_score);
  v_grade := reg_util_pkg.letter_grade(v_rounded_score);
  
  update enrollments set score = v_rounded_score, grade = v_grade where enrollment_id = p_enrollment_id;
  
  p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
  v_scores_saved := v_scores_saved + 1;
  log_action(reg_constants_pkg.c_log_score, v_student_id, null, p_message);
  
  -- Update GPA
  select gpa into v_old_gpa from students where student_id = v_student_id;
  
  -- Recalculate GPA properly using a SELECT statement
  select least(round(avg(score)/reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max)
  into v_new_gpa
  from enrollments
  where student_id = v_student_id and score is not null;
  
  update students set gpa = v_new_gpa where student_id = v_student_id;
  v_gpas_updated := v_gpas_updated + 1;
  log_action(reg_constants_pkg.c_log_gpa_update, v_student_id, null, 'GPA changed from ' || v_old_gpa || ' to ' || v_new_gpa);
 end record_score;

 -- 4. Recalculate GPA (Public)
 procedure recalculate_gpa(
  p_student_id in number,
  p_old_gpa out number,
  p_new_gpa out number
 ) is
  v_avg_score number;
 begin
  select gpa into p_old_gpa from students where student_id = p_student_id;
  
  select avg(score) into v_avg_score from enrollments where student_id = p_student_id and score is not null;
  
  if v_avg_score is null then
   p_new_gpa := null;
  else
   p_new_gpa := least(round(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);
  end if;
  
  update students set gpa = p_new_gpa where student_id = p_student_id;
  v_gpas_updated := v_gpas_updated + 1;
  log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, null, 'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa);
 end recalculate_gpa;

 -- 5. Print Session Summary (Public)
 procedure print_session_summary is
 begin
  dbms_output.put_line('--- Session Summary ---');
  dbms_output.put_line('Session started: ' || to_char(v_session_start, 'DD-MON-YYYY HH24:MI:SS'));
  dbms_output.put_line('Enrolled: ' || v_enrolled_count);
  dbms_output.put_line('Rejected: ' || v_rejected_count);
  dbms_output.put_line('Scores saved: ' || v_scores_saved);
  dbms_output.put_line('Scores rejected: ' || v_scores_rejected);
  dbms_output.put_line('GPA updates: ' || v_gpas_updated);
  dbms_output.put_line('-----------------------');
 end print_session_summary;

 -- 6. Reset Session (Public)
 procedure reset_session is
 begin
  v_enrolled_count := 0;
  v_rejected_count := 0;
  v_scores_saved := 0;
  v_scores_rejected := 0;
  v_gpas_updated := 0;
 end reset_session;

begin
 -- Initialization section
 v_session_start := systimestamp;
 
 -- Read current semester from courses (using max to avoid multiple rows error)
 begin
  select max(semester) into v_current_semester from courses;
 exception
  when others then
   v_current_semester := 'Unknown Semester';
 end;
 
 dbms_output.put_line('registrar_pkg loaded for ' || v_current_semester);
end registrar_pkg;
/




set serveroutput on;

declare
 v_message varchar2(200);
begin
 -- This will trigger the initialization section to print its message
 dbms_output.put_line('--- Testing Registration ---');
 
 -- Test 1: Successful enrollment (using the NUMBER version)
 registrar_pkg.enroll_student(1010, 103, v_message);
 dbms_output.put_line(v_message);
 
 -- Test 2: Successful enrollment (using the VARCHAR2 version)
 registrar_pkg.enroll_student(1001, 'CS101', v_message);
 dbms_output.put_line(v_message);
 
 -- Test 3: Reject due to GPA
 registrar_pkg.enroll_student(1016, 'CS501', v_message);
 dbms_output.put_line(v_message);
 
 -- Test 4: Try to call the private function (this SHOULD fail)
 -- We will comment it out so the block doesn't crash, but you should try to run it once to see the error
 -- dbms_output.put_line(registrar_pkg.can_enroll(1010, 103)); 
end;
/

-- Rollback to undo the test enrollments
rollback;