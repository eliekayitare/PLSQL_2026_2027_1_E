-- =========================================
-- Phase 2: Row-Level Validation Triggers
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- 1. trg_students_validate (R1)
-- ===========================================
-- TRIGGER : trg_students_validate
-- Table : STUDENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE
-- Rules : R1
-- ===========================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
begin
 -- Clean names
 :new.first_name := initcap(trim(:new.first_name));
 :new.last_name := initcap(trim(:new.last_name));
 
 -- Clean email
 :new.email := lower(trim(:new.email));
 
 -- Validate email
 if :new.email not like '%@%.%' then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid email format: ' || :new.email);
 end if;
 
 -- Set default status if missing
 if :new.status is null then
  :new.status := 'Active';
 end if;
 
 -- Validate status
 if :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid status: ' || :new.status);
 end if;
end;
/

-- 2. trg_enrollments_before_insert (R2, R3, R11)
-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rules : R2, R3, R11
-- ===========================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
 v_status students.status%type;
 v_gpa students.gpa%type;
 v_course_code courses.course_code%type;
begin
 -- R2: Defaults
 if :new.enrollment_date is null then
  :new.enrollment_date := sysdate;
 end if;
 if :new.status is null then
  :new.status := 'Active';
 end if;
 
 -- Look up student
 select status, gpa into v_status, v_gpa from students where student_id = :new.student_id;
 
 -- R3: Active status
 if v_status != 'Active' then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active, 'Student ' || :new.student_id);
 end if;
 
 -- Look up course
 select course_code into v_course_code from courses where course_id = :new.course_id;
 
 -- R11: 500-level GPA check
 if v_course_code like 'CS5%' then
  if v_gpa < 3.0 then
   trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'Course ' || v_course_code || ' requires GPA 3.0');
  end if;
 end if;
end;
/

-- 3. trg_enrollments_score (R5, R6)
-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules : R5, R6
-- ===========================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
begin
 -- R6: Grade change check
 if updating('GRADE') and not updating('SCORE') then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change);
 end if;
 
 -- R5: Score validation
 if :new.score is not null then
  if :new.score < 0 or :new.score > 100 then
   trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, 'Score ' || :new.score);
  end if;
  -- Round and set grade
  :new.score := reg_util_pkg.round_score(:new.score);
  :new.grade := reg_util_pkg.letter_grade(:new.score);
 else
  :new.grade := null;
 end if;
end;
/

-- 4. trg_courses_protect (R9)
-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules : R9
-- ===========================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
 v_count number;
begin
 -- Check if DELETING
 if deleting then
  select count(*) into v_count from enrollments where course_id = :old.course_id;
  if v_count > 0 then
   trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use, 'Course ' || :old.course_code);
  end if;
 end if;
 
 -- Check if UPDATING max_students
 if updating('MAX_STUDENTS') then
  select count(*) into v_count from enrollments where course_id = :new.course_id and status = 'Active';
  if :new.max_students < v_count then
   trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low, 'Current active enrollments: ' || v_count);
  end if;
 end if;
end;
/