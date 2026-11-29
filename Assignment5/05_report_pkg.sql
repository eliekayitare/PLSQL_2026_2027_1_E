phase 4

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Reports and tuition
-- Public : tuition_for_student, tuition_for_credits, student_transcript, course_report
-- Rules : R10, R6, R1,
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

create or replace package report_pkg is

function tuition_for_student(p_student_id number) return number;

function tuition_for_credits(p_credits number) return number;
    
procedure student_transcript(p_student_id in number);
procedure course_report(p_department in varchar2 default null);
    
end report_pkg;
/

create or replace package body report_pkg is

-- Tuition functions

function tuition_for_credits(p_credits number) return number is

begin
return p_credits * reg_constants_pkg.c_tuition_rate;
end tuition_for_credits;

function tuition_for_student(p_student_id number) return number is
v_total_credits number;

begin
select nvl(sum(c.credits), 0) into v_total_credits
from enrollments e
join courses c on e.course_id = c.course_id
where e.student_id = p_student_id and e.status = reg_constants_pkg.c_status_active;

return tuition_for_credits(v_total_credits);
end tuition_for_student;

-- student_transcript
procedure student_transcript(p_student_id in number) is
        
v_gpa number;
v_credits number;
v_tuition number;
v_student_name varchar2(100);
    
begin
v_student_name := reg_util_pkg.student_name(p_student_id);
dbms_output.put_line('--- Transcript for ' || v_student_name || ' ---');

-- Cursor FOR loop over enrollments
for rec in (
    select c.course_code, c.course_name, c.credits, e.score, e.grade
    from enrollments e
    join courses c on e.course_id = c.course_id
    where e.student_id = p_student_id and e.status = reg_constants_pkg.c_status_active
    order by c.course_code
    ) 
    
    loop
        dbms_output.put_line( rec.course_code || ' | ' ||  rec.course_name || ' | ' ||  rec.credits || ' credits | ' || 
         nvl(to_char(rec.score), 'Not graded') || ' | ' ||  nvl(rec.grade, 'N/A') );
    end loop;

-- summary data
select nvl(gpa, 0) into v_gpa 
from students 
where student_id = p_student_id;
        
select nvl(sum(c.credits), 0) into v_credits
from enrollments e
join courses c on e.course_id = c.course_id
where e.student_id = p_student_id and e.status = reg_constants_pkg.c_status_active;

v_tuition := tuition_for_student(p_student_id);

dbms_output.put_line(' ');
dbms_output.put_line('GPA: ' || v_gpa);
dbms_output.put_line('Total Credits: ' || v_credits);
dbms_output.put_line('Tuition: ' || reg_util_pkg.format_rwf(v_tuition));

end student_transcript;


-- course_report
procedure course_report(p_department in varchar2 default null) is
        
-- Outer cursor (Explicit)
cursor c_courses is
select c.course_id, c.course_code, c.course_name, c.department
from courses c
where (p_department is null or c.department = p_department);

v_course_id courses.course_id%type;
v_course_code courses.course_code%type;
v_course_name courses.course_name%type;
v_dept_name varchar2(50);
v_score number;
v_grade varchar2(2);
        
-- Variables for grade distribution
v_a number := 0; 
v_b number := 0; 
v_c number := 0; 
v_d number := 0; 
v_f number := 0; 
v_ungraded number := 0;

begin
    dbms_output.put_line('--- Course Report ---');

open c_courses;
loop
fetch c_courses into v_course_id, v_course_code, v_course_name, v_dept_name;
exit when c_courses%notfound;

dbms_output.put_line('Course: ' || v_course_code || ' - ' || v_course_name);
dbms_output.put_line('Seats Left: ' || reg_util_pkg.seats_left(v_course_id));

-- Reset grade counters for this course
v_a := 0; 
v_b := 0; 
v_c := 0; 
v_d := 0; 
v_f := 0; 
v_ungraded := 0;

-- Inner cursor (Parameters)
for rec in (
select score 
from enrollments 
where course_id = v_course_id and status = reg_constants_pkg.c_status_active
) 
loop
if rec.score is null then
v_ungraded := v_ungraded + 1;
else
v_grade := reg_util_pkg.letter_grade(rec.score);
                   
    if v_grade = 'A' then 
    v_a := v_a + 1;
    elsif v_grade = 'B' then 
    v_b := v_b + 1;
    elsif v_grade = 'C' then 
    v_c := v_c + 1;
    elsif v_grade = 'D' then 
    v_d := v_d + 1;
    else 
    v_f := v_f + 1;
    end if;
 end if;
 end loop;

dbms_output.put_line('  Grades -> A: ' || v_a || ' | B: ' || v_b || ' | C: ' || v_c || ' | D: ' || v_d || ' | F: ' || v_f || ' | Ungraded: ' || v_ungraded);
dbms_output.put_line(' ');
end loop;
close c_courses;
end course_report;

end report_pkg;
/

--testing tuition functions
select s.student_id, 
       report_pkg.tuition_for_student(s.student_id) as total_tuition
from students s
where s.student_id between 1001 and 1010
order by s.student_id;

--the total tuition matches the numbers i got in phase 0.

--testing on stduent transcript
set serveroutput on
begin
    report_pkg.student_transcript(1001);
end;
/

--course report test
set serveroutput on;
begin
    report_pkg.course_report('Computer Science');
end;
/

