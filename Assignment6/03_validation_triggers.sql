

Phase 2: Row-Level Validation Triggers, BEFORE

-- ===========================================
-- trigger : trg_students_validate
-- table   : STUDENTS
-- timing  : BEFORE | level: ROW
-- events  : INSERT OR UPDATE
-- rules   : R1
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_students_validate
before insert or update on students
for each row

begin
-- Clean names and email
 :new.first_name := initcap(trim(:new.first_name));
 :new.last_name  := initcap(trim(:new.last_name));
 :new.email      := lower(trim(:new.email));

-- Default status
if :new.status is null then
    :new.status := 'Active';
end if;
    
-- Validate email (must contain '@' and a '.' after it)
if :new.email is null or instr(:new.email, '@') = 0 or instr(:new.email, '.', instr(:new.email, '@')) = 0 then
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'invalid email ''' || :new.email || '''');
 end if;
    
-- Validate status
if :new.status not in ('Active','Inactive','Suspended','Graduated') then
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'invalid status ''' || :new.status || '''');
end if;

end;
/

-- ===========================================
-- trigger : trg_enrollments_before_insert
-- table   : ENROLLMENTS
-- timing  : BEFORE | level: ROW
-- events  : INSERT 
-- rules   : R2, R3, R11
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row

declare
v_status   students.status%type;
v_gpa      students.gpa%type;
v_code     courses.course_code%type;

begin

-- R2: Defaults
if :new.enrollment_date is null then
 :new.enrollment_date := trunc(sysdate);
 end if;
    
if :new.status is null then
 :new.status := 'Active';
end if;
    
-- Look up student and course
select s.status, s.gpa, c.course_code into v_status, v_gpa, v_code
from students s, courses c
where s.student_id = :new.student_id and c.course_id  = :new.course_id;
       
-- R3: Student must be Active
if v_status <> 'Active' then
trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active, 'student ' || :new.student_id || ' is ' || v_status);
end if;
    
-- R11: 500-level course requires GPA >= 3.0
    if substr(v_code, 3, 1) = '5' and v_gpa < 3.0 then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
            v_code || ' requires GPA 3.0; student has ' || v_gpa);
    end if;
end;
/


-- ===========================================
-- trigger : trg_enrollments_score
-- table   : ENROLLMENTS
-- timing  : BEFORE | level: ROW
-- events  : INSERT OR UPDATE OF score, grade 
-- rules   : R5, R6
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row

begin

-- R6: Reject a grade-only change
    if updating('GRADE') and not updating('SCORE') then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
            'enrollment ' || :new.enrollment_id);
    end if;
    
-- R5: Validate and round score, derive grade
if :new.score is not null then

if :new.score < 0 or :new.score > 100 then
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, 'score ' || :new.score);
end if;

 :new.score := reg_util_pkg.round_score(:new.score);
 :new.grade := reg_util_pkg.letter_grade(:new.score);

else
 :new.grade := null;
 end if;
    
end;
/

-- ===========================================
-- trigger : trg_courses_protect
-- table   : COURSES
-- timing  : BEFORE | level: ROW
-- events  : INSERT OR UPDATE OF max_students 
-- rules   : R9
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row

declare
v_count number;
    
begin

if deleting then
select count(*) into v_count from enrollments where course_id = :old.course_id;
        
if v_count > 0 then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :old.course_code || ' has ' || v_count || ' enrollments');
        end if;
    end if;
    
if updating('MAX_STUDENTS') then
 select count(*) into v_count
from enrollments 
where course_id = :old.course_id and status = 'Active';
        
   if :new.max_students < v_count then
   trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low, :old.course_code || ' has ' || v_count || ' active enrollments');
   end if;
end if;
end;
/

