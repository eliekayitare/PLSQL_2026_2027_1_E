-- ===========================================
-- Phase 1: Helper Functions
-- Author: Linda Rabia | ID: 29731
-- ===========================================

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- ===========================================
create or replace function fn_letter_grade (p_score in number) return varchar2 is
begin
 if p_score is null then return null; end if;
 if p_score >= 90 then return 'A';
 elsif p_score >= 80 then return 'B';
 elsif p_score >= 70 then return 'C';
 elsif p_score >= 60 then return 'D';
 else return 'F';
 end if;
end;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2, or 'Unknown student' if not found
-- Rules : None
-- ===========================================
create or replace function fn_student_name (p_student_id in students.student_id%type) return varchar2 is
 v_name students.first_name%type;
begin
 select first_name || ' ' || last_name into v_name from students where student_id = p_student_id;
 return v_name;
exception
 when no_data_found then return 'Unknown student';
end;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : calculates how many active seats are left in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL if course does not exist
-- Rules : R3
-- ===========================================
create or replace function fn_seats_left (p_course_id in courses.course_id%type) return number is
 v_max courses.max_students%type;
 v_active number;
begin
 select max_students into v_max from courses where course_id = p_course_id;
 select count(*) into v_active from enrollments where course_id = p_course_id and status = 'Active';
 return v_max - v_active;
exception
 when no_data_found then return null;
end;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : calculates the average score of graded courses for a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (2 decimal places), or NULL if nothing is graded
-- Rules : R7 (partially, just the average part)
-- ===========================================
create or replace function fn_student_average (p_student_id in students.student_id%type) return number is
 v_avg number;
begin
 select avg(score) into v_avg from enrollments where student_id = p_student_id and score is not null;
 return round(v_avg, 2);
exception
 when no_data_found then return null;
end;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student meets all rules to enroll in a course
-- Params : p_student_id IN, p_course_id IN
-- Returns : VARCHAR2 ('OK' or the first failing rule)
-- Rules : R1, R2, R3, R4
-- ===========================================
create or replace function fn_can_enroll (p_student_id in students.student_id%type, p_course_id in courses.course_id%type) return varchar2 is
 v_status students.status%type;
 v_gpa students.gpa%type;
 v_count number;
 v_seats number;
 v_course_code courses.course_code%type;
begin
 begin
  select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
 exception
  when no_data_found then return 'STUDENT NOT FOUND';
 end;
 if v_status != 'Active' then return 'STUDENT NOT ACTIVE'; end if;
 begin
  select course_code into v_course_code from courses where course_id = p_course_id;
 exception
  when no_data_found then return 'COURSE NOT FOUND';
 end;
 select count(*) into v_count from enrollments where student_id = p_student_id and course_id = p_course_id and status = 'Active';
 if v_count > 0 then return 'ALREADY ENROLLED'; end if;
 v_seats := fn_seats_left(p_course_id);
 if v_seats <= 0 then return 'COURSE FULL'; end if;
 if substr(v_course_code, 1, 1) = '5' and v_gpa < 3.0 then return 'GPA TOO LOW'; end if;
 return 'OK';
end;
/

-- ===========================================
-- Testing the functions inside a SELECT statement
-- ===========================================
select course_code, fn_seats_left(course_id) as seats_left from courses where rownum <= 5;
select student_id, fn_student_name(student_id) as full_name, fn_student_average(student_id) as avg_score from students where rownum <= 5;
select enrollment_id, score, fn_letter_grade(score) as letter_grade from enrollments where score is not null and rownum <= 5;