-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public : enroll_student (2 versions), record_score,
--          recalculate_gpa, print_session_summary,
--          reset_session
-- Author : Mugisha Francois | ID: 20251SEN149
-- ===========================================

create or replace package registrar_pkg as

procedure enroll_student(
p_student_id in number,
p_course_id in number,
p_message out varchar2
);

procedure enroll_student(
p_student_id in number,
p_course_code in varchar2,
p_message out varchar2
);

procedure record_score(
p_enrollment_id in number,
p_score in number,
p_message out varchar2
);

procedure recalculate_gpa(
p_student_id in number,
p_old_gpa out number,
p_new_gpa out number
);

procedure print_session_summary;

procedure reset_session;

end registrar_pkg;
/

-- ===========================================
-- PACKAGE BODY: REGISTRAR_PKG
-- Purpose: Implements enrollment, score management,
--          GPA calculations and session tracking.
-- Private elements: CAN_ENROLL, LOG_ACTION,
--                    session variables and initialization.
-- Author: Mugisha Francois | ID: 20251SEN149
-- ===========================================

create or replace package body registrar_pkg as

-- ===========================================
-- PRIVATE SESSION VARIABLES
-- Purpose: Track activities performed during
--          the current database session.
-- ===========================================

v_students_enrolled number := 0;
v_enrollment_rejections number := 0;
v_scores_saved number := 0;
v_scores_rejected number := 0;
v_gpas_updated number := 0;

v_session_start timestamp;
v_current_semester courses.semester%type;

-- ===========================================
-- PRIVATE FUNCTION: CAN_ENROLL
-- Purpose: Validates student course eligibility.
-- Returns: 'OK' or the first rejection reason.
-- ===========================================

function can_enroll(
p_student_id in number,
p_course_id in number
) return varchar2
is
v_student_status students.status%type;
v_student_gpa students.gpa%type;
v_course_code courses.course_code%type;
v_count number;
begin

-- 1. Check whether the student exists.
select count(*)
into v_count
from students
where student_id = p_student_id;

if v_count = 0 then
return 'STUDENT NOT FOUND';
end if;

-- 2. Check whether the student is active.
select status, gpa
into v_student_status, v_student_gpa
from students
where student_id = p_student_id;

if v_student_status <> reg_constants_pkg.c_student_active_status then
return 'STUDENT NOT ACTIVE';
end if;

-- 3. Check whether the course exists.
select count(*)
into v_count
from courses
where course_id = p_course_id;

if v_count = 0 then
return 'COURSE NOT FOUND';
end if;

select course_code
into v_course_code
from courses
where course_id = p_course_id;

-- 4. Check for duplicate enrollment.
select count(*)
into v_count
from enrollments
where student_id = p_student_id
and course_id = p_course_id;

if v_count > 0 then
return 'ALREADY ENROLLED';
end if;

-- 5. Check whether the course is full.
if reg_util_pkg.seats_left(p_course_id) <= 0 then
return 'COURSE FULL';
end if;

-- 6. Check the GPA requirement for 500-level courses.
if regexp_substr(v_course_code, '[0-9]') = '5'
and nvl(v_student_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level then
return 'GPA TOO LOW';
end if;

return 'OK';

end can_enroll;

-- ===========================================
-- PRIVATE PROCEDURE: LOG_ACTION
-- Purpose: Records registrar activities in
--          REGISTRAR_LOG.
-- Parameters:
--   p_action     - Type of activity.
--   p_student_id - Student involved.
--   p_course_id  - Course involved (optional).
--   p_details    - Additional information (optional).
-- ===========================================

procedure log_action(
p_action in registrar_log.action%type,
p_student_id in registrar_log.student_id%type,
p_course_id in registrar_log.course_id%type default null,
p_details in registrar_log.details%type default null
)
is
begin

insert into registrar_log(
log_id,
action,
student_id,
course_id,
details
)
values(
registrar_log_seq.nextval,
p_action,
p_student_id,
p_course_id,
p_details
);

end log_action;


-- ===========================================
-- PUBLIC PROCEDURE: ENROLL_STUDENT (NUMBER)
-- Purpose: Enrolls a student using a course ID.
-- ===========================================

procedure enroll_student(
p_student_id in number,
p_course_id in number,
p_message out varchar2
)
is
v_result varchar2(50);
v_student_name varchar2(101);
v_course_code courses.course_code%type;
begin

-- Check whether the student can enroll.
v_result := can_enroll(p_student_id, p_course_id);

if v_result <> 'OK' then

log_action(
reg_constants_pkg.c_log_enroll_rejected,
p_student_id,
p_course_id,
v_result
);

v_enrollment_rejections := v_enrollment_rejections + 1;
p_message := 'Rejected: ' || v_result;
return;

end if;

-- Get the student's full name.
v_student_name := reg_util_pkg.student_name(p_student_id);

-- Get the course code.
select course_code
into v_course_code
from courses
where course_id = p_course_id;

-- Create the enrollment.
insert into enrollments(
enrollment_id,
student_id,
course_id,
enrollment_date,
status
)
values(
enrollment_seq.nextval,
p_student_id,
p_course_id,
sysdate,
reg_constants_pkg.c_enrollment_active_status
);

-- Record the successful enrollment.
log_action(
reg_constants_pkg.c_log_enroll,
p_student_id,
p_course_id,
'Student enrolled successfully'
);

v_students_enrolled := v_students_enrolled + 1;

-- Prepare the success message.
p_message := 'Enrolled: ' || v_student_name ||
             ' in ' || v_course_code ||
             ' (' || v_current_semester || ')';

end enroll_student;

-- ===========================================
-- PUBLIC PROCEDURE: ENROLL_STUDENT (VARCHAR2)
-- Purpose: Enrolls a student using a course code.
-- ===========================================

procedure enroll_student(
p_student_id in number,
p_course_code in varchar2,
p_message out varchar2
)
is
v_course_id courses.course_id%type;
begin

-- Find the course ID using its course code.
begin

select course_id
into v_course_id
from courses
where course_code = p_course_code;

exception
when no_data_found then

log_action(
reg_constants_pkg.c_log_enroll_rejected,
p_student_id,
null,
'COURSE NOT FOUND'
);

v_enrollment_rejections := v_enrollment_rejections + 1;
p_message := 'Rejected: COURSE NOT FOUND';
return;

end;

-- Reuse the NUMBER overload.
enroll_student(
p_student_id,
v_course_id,
p_message
);

end enroll_student;

-- ===========================================
-- PUBLIC PROCEDURE: RECORD_SCORE
-- Purpose: Validates, rounds and records a score.
-- Parameters:
--   p_enrollment_id - Enrollment being graded.
--   p_score         - Score submitted.
--   p_message       - Result of the operation.
-- ===========================================

procedure record_score(
p_enrollment_id in number,
p_score in number,
p_message out varchar2
)
is
v_student_id enrollments.student_id%type;
v_course_id enrollments.course_id%type;
v_rounded_score enrollments.score%type;
v_grade enrollments.grade%type;
begin

-- Find the student and course for this enrollment.
begin

select student_id, course_id
into v_student_id, v_course_id
from enrollments
where enrollment_id = p_enrollment_id;

exception
when no_data_found then
p_message := 'Rejected: ENROLLMENT NOT FOUND';
v_scores_rejected := v_scores_rejected + 1;
return;

end;

-- Reject scores outside the permitted range.
if p_score is null
or p_score < reg_constants_pkg.c_score_min
or p_score > reg_constants_pkg.c_score_max then

log_action(
reg_constants_pkg.c_log_score_rejected,
v_student_id,
v_course_id,
'INVALID SCORE: ' || nvl(to_char(p_score), 'NULL')
);

v_scores_rejected := v_scores_rejected + 1;
p_message := 'Rejected: INVALID SCORE';
return;

end if;

-- Round the score and determine its grade.
v_rounded_score := reg_util_pkg.round_score(p_score);
v_grade := reg_util_pkg.letter_grade(v_rounded_score);

-- Save the score and grade.
update enrollments
set score = v_rounded_score,
    grade = v_grade
where enrollment_id = p_enrollment_id;

-- Record the successful score operation.
log_action(
reg_constants_pkg.c_log_score,
v_student_id,
v_course_id,
'Score: ' || v_rounded_score || ' (' || v_grade || ')'
);

v_scores_saved := v_scores_saved + 1;

p_message := 'Score saved: ' || v_rounded_score ||
             ' (' || v_grade || ')';

end record_score;


-- ===========================================
-- PUBLIC PROCEDURE: RECALCULATE_GPA
-- Purpose: Recalculates and updates a student's GPA.
-- Parameters:
--   p_student_id - Student whose GPA is recalculated.
--   p_old_gpa    - GPA before recalculation.
--   p_new_gpa    - GPA after recalculation.
-- ===========================================


-- ===========================================
-- PUBLIC PROCEDURE: RECALCULATE_GPA
-- Purpose: Recalculates and updates a student's GPA.
-- Parameters:
--   p_student_id - Student whose GPA is recalculated.
--   p_old_gpa    - GPA before recalculation.
--   p_new_gpa    - GPA after recalculation.
-- ===========================================

procedure recalculate_gpa(
p_student_id in number,
p_old_gpa out number,
p_new_gpa out number
)
is
v_average_score number;
v_graded_count number;
begin

-- Get the student's current GPA.
select gpa
into p_old_gpa
from students
where student_id = p_student_id;

p_new_gpa := p_old_gpa;

-- Calculate the average of recorded scores.
select count(score), avg(score)
into v_graded_count, v_average_score
from enrollments
where student_id = p_student_id
and score is not null;

-- Recalculate only when at least one graded course exists.
if v_graded_count > 0 then

p_new_gpa := round(
least(
v_average_score / reg_constants_pkg.c_gpa_divisor,
reg_constants_pkg.c_gpa_max
),
2
);

-- Update and log only when the GPA changes.
if p_new_gpa <> p_old_gpa then

update students
set gpa = p_new_gpa
where student_id = p_student_id;

log_action(
reg_constants_pkg.c_log_gpa_update,
p_student_id,
null,
'GPA changed from ' || p_old_gpa ||
' to ' || p_new_gpa
);

v_gpas_updated := v_gpas_updated + 1;

end if;

end if;

end recalculate_gpa;


-- ===========================================
-- PUBLIC PROCEDURE: PRINT_SESSION_SUMMARY
-- Purpose: Displays registrar activities in
--          the current database session.
-- ===========================================

procedure print_session_summary
is
begin

dbms_output.put_line('===== REGISTRAR SESSION SUMMARY =====');

dbms_output.put_line(
'Session started: ' || to_char(v_session_start, 'DD-MON-YYYY HH24:MI:SS')
);

dbms_output.put_line(
'Current semester: ' || v_current_semester
);

dbms_output.put_line(
'Students enrolled: ' || v_students_enrolled
);

dbms_output.put_line(
'Enrollment rejections: ' || v_enrollment_rejections
);

dbms_output.put_line(
'Scores saved: ' || v_scores_saved
);

dbms_output.put_line(
'Scores rejected: ' || v_scores_rejected
);

dbms_output.put_line(
'GPAs updated: ' || v_gpas_updated
);

dbms_output.put_line('====================================');

end print_session_summary;

-- ===========================================
-- PUBLIC PROCEDURE: RESET_SESSION
-- Purpose: Resets all registrar session counters.
-- ===========================================

procedure reset_session
is
begin

v_students_enrolled := 0;
v_enrollment_rejections := 0;
v_scores_saved := 0;
v_scores_rejected := 0;
v_gpas_updated := 0;

dbms_output.put_line('Registrar session counters reset.');

end reset_session;

-- ===========================================
-- PACKAGE INITIALIZATION
-- Purpose: Initializes the current semester
--          when the package is first loaded.
-- ===========================================

begin
v_session_start := systimestamp;

select semester
into v_current_semester
from courses
where rownum = 1;

dbms_output.put_line(
'REGISTRAR_PKG loaded for ' || v_current_semester
);


end registrar_pkg;
/