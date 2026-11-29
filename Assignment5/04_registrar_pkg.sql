
--Phase 3: registrar_pkg, Private Routines, State and Initialization 

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA 
-- Public : enroll_student (2 versions), record_score,recalculate_gpa, print_session_summary, reset_session
-- Rules : R1, R2, R3, R4, R5, R6, R7, R8, R9
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

--specification

create or replace package registrar_pkg is

procedure enroll_student(p_student_id in number, p_course_id in number, p_message out varchar2);
    
procedure enroll_student( p_student_id in number, p_course_code in varchar2, p_message out varchar2);
    
procedure record_score(p_enrollment_id in number, p_score in number, p_message out varchar2);
    
procedure recalculate_gpa( p_student_id in number, p_old_gpa out number, p_new_gpa out number);

procedure print_session_summary;
    
procedure reset_session;
    
end registrar_pkg;
/

--body

create or replace package body registrar_pkg is

-- private variables

v_session_start_time timestamp := systimestamp;
v_semester varchar2(20);
    
v_enrolled_count   number := 0;
v_rejected_count   number := 0;
v_scores_saved     number := 0;
v_scores_rejected  number := 0;
v_gpa_updates      number := 0;

--private  routines    
-- Private function to check rules in  order
function can_enroll(p_student_id number, p_course_id number) return varchar2 is
        
v_status students.status%type;
v_gpa students.gpa%type;
v_course_code courses.course_code%type;
v_already_enrolled number;

begin
-- Check 1: Student Exists
begin
select status, nvl(gpa, 0) into v_status, v_gpa
from students 
where student_id = p_student_id;
        
exception
when no_data_found then return 'STUDENT NOT FOUND';
end;

-- Check 2: Student Active (R1)
if v_status != reg_constants_pkg.c_status_active then
return 'STUDENT NOT ACTIVE';
end if;

-- Check 3: Course Exists
begin
select course_code into v_course_code
from courses 
where course_id = p_course_id;

exception
when no_data_found then return 'COURSE NOT FOUND';
end;

-- Check 4: Already Enrolled (R2)
select count(*) into v_already_enrolled
from enrollments 
where student_id = p_student_id and course_id = p_course_id;
        
if v_already_enrolled > 0 then
return 'ALREADY ENROLLED';
end if;

-- Check 5: Course Full (R3)
if reg_util_pkg.seats_left(p_course_id) <= 0 then
 return 'COURSE FULL';
end if;

-- Check 6: GPA for 500-level (R4)
if substr(v_course_code, 3, 1) = '5' and v_gpa < reg_constants_pkg.c_min_gpa_500 then
return 'GPA TOO LOW';
end if;

-- If all checks 
return 'OK';
 end can_enroll;

-- Private procedure to log actions (R8)
procedure log_action(p_action varchar2, p_student_id number, p_course_id number, p_details varchar2) is

begin
insert into registrar_log (log_id, action, student_id, course_id, details)
values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);

end log_action;

-- public procedures

-- enroll_student (Version 1 - by ID)
procedure enroll_student(p_student_id in number, p_course_id in number, p_message out varchar2) is
v_check varchar2(50);
v_student_name varchar2(100);
v_course_code varchar2(20);

begin
v_check := can_enroll(p_student_id, p_course_id);

if v_check = 'OK' then
-- Insert enrollment
insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, reg_constants_pkg.c_status_active);
            
-- Log success
log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, 'Success');
v_enrolled_count := v_enrolled_count + 1;
            
-- Build message
v_student_name := reg_util_pkg.student_name(p_student_id);
select course_code into v_course_code 
from courses 
where course_id = p_course_id;
p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || v_semester || ')';
else
-- Log rejection
    log_action(reg_constants_pkg.c_log_enroll_reject, p_student_id, p_course_id, v_check);
    
    v_rejected_count := v_rejected_count + 1;
            
    p_message := 'Rejected: ' || v_check;
end if;
end enroll_student;

-- enroll_student (Version 2 - by Code)
procedure enroll_student(p_student_id in number, p_course_code in varchar2, p_message out varchar2) is
v_course_id number;

begin

begin
select course_id into v_course_id from courses where course_code = p_course_code;
        
exception
when no_data_found then
                
v_rejected_count := v_rejected_count + 1;
p_message := 'Rejected: COURSE NOT FOUND';
return;
end;

-- Call version 1
enroll_student(p_student_id, v_course_id, p_message);
end enroll_student;

-- record_score
procedure record_score(p_enrollment_id in number, p_score in number, p_message out varchar2) is
        
v_student_id number;
v_course_id number;
v_rounded_score number;
v_grade varchar2(2);

begin
        
-- Check if enrollment exists
begin
select student_id, course_id into v_student_id, v_course_id
from enrollments 
where enrollment_id = p_enrollment_id;

exception
when no_data_found then
v_scores_rejected := v_scores_rejected + 1;
p_message := 'Rejected: ENROLLMENT NOT FOUND';
return;
end;

-- Check range (R5)
if p_score < reg_constants_pkg.c_min_score or p_score > reg_constants_pkg.c_max_score then

log_action(reg_constants_pkg.c_log_score_reject, v_student_id, v_course_id, 'Score out of bounds');

v_scores_rejected := v_scores_rejected + 1;

p_message := 'Rejected: SCORE OUT OF BOUNDS';
return;
end if;

-- Round and grade
v_rounded_score := reg_util_pkg.round_score(p_score);
v_grade := reg_util_pkg.letter_grade(v_rounded_score);

-- Update
update enrollments
set score = v_rounded_score, grade = v_grade
where enrollment_id = p_enrollment_id;

log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id, 'Score updated');
v_scores_saved := v_scores_saved + 1;
p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
end record_score;

-- recalculate_gpa
procedure recalculate_gpa(p_student_id in number, p_old_gpa out number, p_new_gpa out number) is
v_count number;
v_avg number;
    
begin
-- Get old GPA
select nvl(gpa, 0) into p_old_gpa 
from students 
where student_id = p_student_id;

-- Get average of graded scores
select count(*), avg(score) into v_count, v_avg
from enrollments 
where student_id = p_student_id and score is not null;

if v_count > 0 then

-- Calculate (R7)
p_new_gpa := round(v_avg / reg_constants_pkg.c_gpa_divisor, 2);

if p_new_gpa > reg_constants_pkg.c_gpa_max then
p_new_gpa := reg_constants_pkg.c_gpa_max;
end if;

-- Update student table
update students set gpa = p_new_gpa where student_id = p_student_id;
            
log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, null, 'GPA Updated');
v_gpa_updates := v_gpa_updates + 1;
else
p_new_gpa := p_old_gpa;
end if;
end recalculate_gpa;

-- print_session_summary
procedure print_session_summary is

begin
dbms_output.put_line('Session started: ' || to_char(v_session_start_time, 'YYYY-MM-DD HH24:MI:SS'));
dbms_output.put_line('Enrolled: ' || v_enrolled_count || ', Rejected: ' || v_rejected_count);
dbms_output.put_line('Scores saved: ' || v_scores_saved || ', Scores rejected: ' || v_scores_rejected);
dbms_output.put_line('GPA updates: ' || v_gpa_updates);
end print_session_summary;

-- reset_session
procedure reset_session is

begin
v_enrolled_count := 0;
v_rejected_count := 0;
v_scores_saved := 0;
v_scores_rejected := 0;
v_gpa_updates := 0;
end reset_session;

-- initialization

begin
select max(semester) into v_semester 
from courses;
dbms_output.put_line('registrar_pkg loaded for ' || v_semester);
    
end registrar_pkg;
/

--testing the initialiazation and session date
set serveroutput on;
begin
    registrar_pkg.print_session_summary;
end;
/

--testing the enrollment logic and overloading
set serveroutput on;
declare
    v_msg varchar2(400);
begin
dbms_output.put_line('--- Testing Enrollment ---');

-- 1. Enrollment (ID version)
registrar_pkg.enroll_student(1010, 103, v_msg);
dbms_output.put_line('Test 1 (Success): ' || v_msg);
    
-- 2. Double Enrollment (fail R2)
registrar_pkg.enroll_student(1010, 103, v_msg);
dbms_output.put_line('Test 2 (Already Enrolled): ' || v_msg);
    
-- 3. Enrollment by Course Code 
registrar_pkg.enroll_student(1020, 'CS101', v_msg);
dbms_output.put_line('Test 3 (By Code): ' || v_msg);
end;
/

--testing score and gpa
set serveroutput on

declare
    v_msg varchar2(400);
    v_old_gpa number;
    v_new_gpa number;
    v_enrollment_id number;
begin

-- Finding the enrollment_id we just created for student 1010
select max(enrollment_id) into v_enrollment_id 
from enrollments 
where student_id = 1010;

-- 1. Test score rounding 
registrar_pkg.record_score(v_enrollment_id, 87.3, v_msg);
    dbms_output.put_line('Test 4 : ' || v_msg);

-- 2. Testing rejected score 
registrar_pkg.record_score(v_enrollment_id, 105, v_msg);
dbms_output.put_line('Test 5 rejected: ' || v_msg);

-- 3. Testing GPA recalculation (R7)
registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('Test 6 GPA: Old: ' || v_old_gpa || ' -> New: ' || v_new_gpa);
end;
/

-- testing the reset_session procedure
set serveroutput on
begin
dbms_output.put_line('Final Session Summary ');
registrar_pkg.print_session_summary;
    
dbms_output.put_line('Resetting Session ');
 registrar_pkg.reset_session;
    
dbms_output.put_line(' Summary After Reset ');
 registrar_pkg.print_session_summary;
end;
/

rollback;


