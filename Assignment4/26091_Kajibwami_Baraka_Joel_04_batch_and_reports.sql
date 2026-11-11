-- ===========================================
-- 04_batch_and_reports.sql
-- PURPOSE: Batch GPA processing and course reports
-- AUTHOR: KAJIBWAMI BARAKA Joel ID: 26091
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates gpas for active students with enough graded courses
-- Params  : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- ===========================================
create or replace procedure pr_recalculate_all_gpas (p_min_graded in number default 1, p_changed out number, p_unchanged out number)is
cursor c_students is select s.student_id
from students s where s.status = 'Active'
and (select count(*)
from enrollments e where e.student_id = s.student_id and e.score is not null) >= p_min_graded;
                
v_old_gpa number;
v_new_gpa number;
begin
p_changed := 0;
p_unchanged := 0;
for r_student in c_students loop
pr_recalculate_gpa(
r_student.student_id,
v_old_gpa,
v_new_gpa);
if v_old_gpa is not null
and v_new_gpa is not null
and v_old_gpa <> v_new_gpa then
p_changed := p_changed + 1;
else
p_unchanged := p_unchanged + 1;
end if;
end loop;
end;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints course enrollment, score and grade statistics
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- ===========================================
create or replace procedure pr_course_report (p_department in varchar2 default null)is
    -- explicit outer cursor
cursor c_courses is
select course_id, course_code, course_name, instructor, department
from courses where p_department is null
or department = p_department order by department, course_code;

    -- parameterized inner cursor
cursor c_enrollments (p_course_id in courses.course_id%type) is
select score from enrollments where course_id = p_course_id;

v_course_id courses.course_id%type;
v_course_code courses.course_code%type;
v_course_name courses.course_name%type;
v_instructor courses.instructor%type;
v_department courses.department%type;

v_seats_left number;
v_graded number;
v_score enrollments.score%type;
v_score_total number;
v_average number;

v_a number;
v_b number;
v_c number;
v_d number;
v_f number;

v_total_courses number := 0;
v_total_graded number := 0;
v_total_score number := 0;
v_total_a number := 0;
v_total_b number := 0;
v_total_c number := 0;
v_total_d number := 0;
v_total_f number := 0;
begin
dbms_output.put_line('======================================');
dbms_output.put_line('AUCA REGISTRAR COURSE REPORT');
dbms_output.put_line('Department: ' || nvl(p_department, 'ALL DEPARTMENTS'));
dbms_output.put_line('======================================');
open c_courses;
loop
fetch c_courses into v_course_id, v_course_code, v_course_name, v_instructor, v_department;
exit when c_courses%notfound;
v_total_courses := v_total_courses + 1;
v_graded := 0;
v_score_total := 0;
v_a := 0;
v_b := 0;
v_c := 0;
v_d := 0;
v_f := 0;
v_seats_left := fn_seats_left(v_course_id);

        -- inner cursor loop; CASE counts the grade distribution
for r_enrollment in c_enrollments(v_course_id) loop
v_score := r_enrollment.score;

if v_score is not null then
v_graded := v_graded + 1;
v_score_total := v_score_total + v_score;
case
when v_score >= 90 then
v_a := v_a + 1;
when v_score >= 80 then
v_b := v_b + 1;
when v_score >= 70 then
v_c := v_c + 1;
when v_score >= 60 then
v_d := v_d + 1;
else
v_f := v_f + 1;
end case;
end if;
end loop;
if v_graded > 0 then
v_average := round(v_score_total / v_graded, 2);
else
v_average := null;
end if;
        
v_total_graded := v_total_graded + v_graded;
v_total_score := v_total_score + v_score_total;
v_total_a := v_total_a + v_a;
v_total_b := v_total_b + v_b;
v_total_c := v_total_c + v_c;
v_total_d := v_total_d + v_d;
v_total_f := v_total_f + v_f;
dbms_output.put_line('--------------------------------------');
dbms_output.put_line('Course: ' || v_course_code || ' - ' || v_course_name);
dbms_output.put_line('Instructor: ' || v_instructor);
dbms_output.put_line('Department: ' || v_department);
dbms_output.put_line('Seats left: ' || v_seats_left);
dbms_output.put_line('Number graded: ' || v_graded);
dbms_output.put_line('Average score: ' || nvl(to_char(v_average), 'N/A'));
dbms_output.put_line('Grades: A=' || v_a || ', B=' || v_b || ', C=' || v_c || ', D=' || v_d || ', F=' || v_f);
end loop;
close c_courses;
dbms_output.put_line('======================================');
dbms_output.put_line('DEPARTMENT TOTAL');
dbms_output.put_line('Courses: ' || v_total_courses);
dbms_output.put_line('Graded enrollments: ' || v_total_graded);
if v_total_graded > 0 then
dbms_output.put_line('Overall average score: ' || to_char(round(v_total_score / v_total_graded, 2)));
else
dbms_output.put_line('Overall average score: N/A');
end if;
dbms_output.put_line('Grade totals: A=' || v_total_a || ', B=' || v_total_b || ', C=' || v_total_c || ', D=' || v_total_d || 
', F=' || v_total_f);
dbms_output.put_line('======================================');
exception
when others then
if c_courses%isopen then
close c_courses;
end if;
raise;
end;
/

-- test 3.1: positional notation, then named notation
set serveroutput on;

declare
v_changed number;
v_unchanged number;
begin
pr_recalculate_all_gpas(1, v_changed, v_unchanged);
dbms_output.put_line('students with changed gpa: ' || v_changed);
dbms_output.put_line('students with unchanged gpa: ' || v_unchanged);
end;
/

-- test 3.2: positional, named and default parameter calls
begin
pr_course_report('Computer Science');
pr_course_report(p_department => 'English');
pr_course_report;
end;
/
