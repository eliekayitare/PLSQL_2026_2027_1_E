-- ===========================================
-- procedure 1: pr_log_action
-- purpose: record a registrar action in registrar_log
-- parameters:
--   p_action in - action being recorded
--   p_student_id in - student involved
--   p_course_id in - course involved (optional)
--   p_details in - additional details (optional)
-- requirement: R8
-- author: Mugisha Francois | ID: 20251SEN149
-- ===========================================

create or replace procedure pr_log_action(p_action in registrar_log.action%type,
p_student_id in registrar_log.student_id%type,
p_course_id in registrar_log.course_id%type default null,
p_details in registrar_log.details%type default null
)
is
begin
insert into registrar_log(log_id,
action,
student_id,
course_id,
details
)
values (
registrar_log_seq.nextval,
p_action,
p_student_id,
p_course_id,
p_details);
end;
/

-- ===========================================
-- PROCEDURE 2: PR_ROUND_SCORE
-- PURPOSE: Rounds a score to the nearest 0.5.
--
-- PARAMETERS:
--   p_score IN OUT - Score to be rounded.
--
-- REQUIREMENTS: R5
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

set serveroutput on
create or replace procedure pr_round_score(p_score in out number)
is
begin
p_score:=round(p_score*2)/2;
end;
/
declare
v_score number:=87.3;
begin
pr_round_score(v_score);
dbms_output.put_line('round score '||v_score);
end;
/

-- ===========================================
-- PROCEDURE 3: PR_ENROLL_STUDENT
-- PURPOSE: Enrolls a student in a course.
--
-- PARAMETERS:
--   p_student_id IN  - Student to enroll.
--   p_course_id   IN  - Course to enroll in.
--   p_message     OUT - Enrollment result message.
--
-- REQUIREMENTS: R1, R2, R3, R4, R8
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace procedure pr_enroll_student(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
is
    v_result varchar2(30);
    v_student_name varchar2(101);
    v_course_code courses.course_code%type;
begin
    -- check whether enrollment is allowed
    v_result := fn_can_enroll(p_student_id, p_course_id);

    if v_result = 'OK' then

        -- get student name
        v_student_name := fn_student_name(p_student_id);

        -- get course code
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

        -- insert the enrollment
        insert into enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        values (
            enrollment_seq.nextval,
            p_student_id,
            p_course_id,
            sysdate,
            'Active'
        );

        -- record successful enrollment
pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );
 p_message := 'Enrolled: ' || v_student_name ||
     ' in ' || v_course_code;

    else
        -- record rejected enrollment
 pr_log_action(
'ENROLL_REJECTED',
p_student_id,
p_course_id,
v_result
        );
p_message := 'Rejected: ' || v_result;
 end if;
end;
/

-- ===========================================
-- PROCEDURE 4: PR_RECORD_SCORE
-- PURPOSE: Records and validates a student's score.
--
-- PARAMETERS:
--   p_enrollment_id IN  - Enrollment to update.
--   p_score         IN  - Score to record.
--   p_message       OUT - Result message.
--
-- REQUIREMENTS: R5, R6, R8
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace procedure pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
is
    v_score number := p_score;
    v_grade varchar2(2);
begin
    -- reject scores outside the allowed range
    if p_score < 0 or p_score > 100 then

        pr_log_action(
            'SCORE_REJECTED',
            null,
            null,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: score must be between 0 and 100';
        return;
    end if;

    -- round the score to the nearest 0.5
    pr_round_score(v_score);

    -- calculate the letter grade
    v_grade := fn_letter_grade(v_score);

    -- update the enrollment
    update enrollments
    set score = v_score,
        grade = v_grade
    where enrollment_id = p_enrollment_id;

    -- check whether the enrollment exists
    if sql%rowcount = 0 then

        pr_log_action(
            'SCORE_REJECTED',
            null,
            null,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: enrollment not found';

    else

        -- record successful score entry
        pr_log_action(
            'SCORE',
            null,
            null,
            'Enrollment ' || p_enrollment_id ||
            ', score ' || v_score ||
            ', grade ' || v_grade
        );

        p_message := 'Score recorded: ' || v_score ||
                     ', Grade: ' || v_grade;

    end if;
end;
/

-- ===========================================
-- PROCEDURE 5: PR_RECALCULATE_GPA
-- PURPOSE: Recalculates a student's GPA using graded scores.
--
-- PARAMETERS:
--   p_student_id IN  - Student whose GPA is recalculated.
--   p_old_gpa    OUT - Previous GPA.
--   p_new_gpa    OUT - Recalculated GPA.
--
-- REQUIREMENTS: R7, R8
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace procedure pr_recalculate_gpa(
   p_student_id IN students.student_id%TYPE,
   p_old_gpa OUT NUMBER,
   p_new_gpa OUT NUMBER
)
is
v_average number;
begin
select gpa
into p_old_gpa
from students
where student_id = p_student_id;
v_average := fn_student_average(p_student_id);
if v_average is null then
p_new_gpa := p_old_gpa;
return;
end if;
p_new_gpa := least(4.00, round(v_average / 25, 2));
if p_new_gpa <> p_old_gpa then
update students
set gpa = p_new_gpa
 where student_id = p_student_id;
pr_log_action(
'GPA_UPDATE',
p_student_id,
null,
'Old GPA: ' || p_old_gpa ||
', New GPA: ' || p_new_gpa
        );
    end if;
end;
/

