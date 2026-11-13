-- phase 2: core procedures

--2.1-- procedure: pr_log_action
-- purpose: records actions in registrar_log
-- parameters:
--   p_action in
--   p_student_id in
--   p_course_id in default null
--   p_details in default null
-- returns: nothing
-- rules: R8
-- author: IRADUKUNDA Pacifique | id: 29752
-- ===========================================
set serveroutput on;
set linesize 200;

create or replace procedure pr_log_action(
    p_action     registrar_log.action%type,
    p_student_id registrar_log.student_id%type,
    p_course_id  registrar_log.course_id%type default null,
    p_details    registrar_log.details%type default null
)
is
begin
    insert into registrar_log (
        log_id,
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
        p_details
    );
end pr_log_action;
/

-- ===========================================
--2.2-- procedure: pr_round_score
-- purpose: rounds a score to the nearest 0.5
-- parameters: p_score in out number
-- returns: modified score through p_score
-- rules: r5
-- ===========================================
set serveroutput on;

create or replace procedure pr_round_score(
    p_score in out number
)
is
begin
    p_score := round(p_score * 2) / 2;
end;
/

set serveroutput on;

-- ===========================================
--2.3-- procedure: pr_enroll_student
-- purpose: enrolls a student in a course
-- parameters:
--   p_student_id in
--   p_course_id in
--   p_message out varchar2
-- returns: enrollment result message
-- rules: r1, r2, r3, r4, r8
-- ===========================================

create or replace procedure pr_enroll_student (
    p_student_id in enrollments.student_id%type,
    p_course_id  in enrollments.course_id%type,
    p_message    out varchar2
) is
    v_check_result varchar2(100);
    v_student_name varchar2(100);
    v_course_code  varchar2(20);
begin
    -- check if enrollment is allowed using fn_can_enroll
    v_check_result := fn_can_enroll(p_student_id, p_course_id);

    if v_check_result = 'ok' then
        -- insert the new active enrollment
        insert into enrollments (
            enrollment_id, student_id, course_id, enrollment_date, status, score, grade
        )
        values (
            enrollment_seq.nextval, p_student_id, p_course_id, sysdate, 'active', null, null
        );
            
        -- fetch student name and course code for the message
        v_student_name := fn_student_name(p_student_id);
        
        select course_code into v_course_code 
        from courses 
        where course_id = p_course_id;

        -- log successful enrollment
        pr_log_action(
            p_action     => 'enroll',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => 'enrolled successfully'
        );
        
        -- build success message
        p_message := 'enrolled: ' || v_student_name || ' in ' || v_course_code;
    else
        -- log rejected enrollment with reason in details
        pr_log_action(
            p_action     => 'enroll_rejected',
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => v_check_result
        );
        
        -- build rejection message
        p_message := 'rejected: ' || v_check_result;
    end if;
end pr_enroll_student;
/

-- ===========================================
--2.4-- procedure: pr_record_score
-- purpose: records or updates a score for an enrollment, validates range, rounds score, assigns grade, and logs the action
-- parameters:
--   p_enrollment_id in enrollments.enrollment_id%type
--   p_score         in enrollments.score%type
--   p_message       out varchar2
-- returns: success or rejection message through out parameter
-- rules: r5, r6, r8, r9
-- ===========================================
set serveroutput on;

create or replace procedure pr_record_score (
    p_enrollment_id in enrollments.enrollment_id%type,
    p_score         in enrollments.score%type,
    p_message       out varchar2
) is
    v_old_score   enrollments.score%type;
    v_new_score   enrollments.score%type := p_score;
    v_new_grade   enrollments.grade%type;
    v_student_id  enrollments.student_id%type;
    v_course_id   enrollments.course_id%type;
    v_count       number;
begin
    -- 1. check if score is within valid range (0 to 100) (r5)
    if p_score is null or p_score < 0 or p_score > 100 then
        pr_log_action(
            p_action     => 'score_rejected',
            p_student_id => null,
            p_course_id  => null,
            p_details    => 'score out of range (0-100)'
        );
        p_message := 'rejected, score unchanged';
        return;
    end if;

    -- 2. check if enrollment exists
    select count(*) 
    into v_count 
    from enrollments 
    where enrollment_id = p_enrollment_id;

    if v_count = 0 then
        pr_log_action(
            p_action     => 'score_rejected',
            p_student_id => null,
            p_course_id  => null,
            p_details    => 'enrollment id not found'
        );
        p_message := 'rejected, enrollment not found';
        return;
    end if;

    -- 3. fetch existing enrollment details
    select score, student_id, course_id
    into v_old_score, v_student_id, v_course_id
    from enrollments
    where enrollment_id = p_enrollment_id;

    -- 4. round the score using pr_round_score (r5)
    pr_round_score(v_new_score);

    -- 5. determine letter grade using fn_letter_grade (r6)
    v_new_grade := fn_letter_grade(v_new_score);

    -- 6. update the enrollment record
    update enrollments
    set score = v_new_score,
        grade = v_new_grade
    where enrollment_id = p_enrollment_id;

    -- 7. log successful score recording (r8)
    pr_log_action(
        p_action     => 'score',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'old score: ' || nvl(to_char(v_old_score), 'none') || ', new score: ' || v_new_score || ' (' || v_new_grade || ')'
    );

    -- 8. set success message
    p_message := 'score saved: ' || v_new_score || ' (' || v_new_grade || ')';
end pr_record_score;
/

set serveroutput on;

-- ===========================================
--2.5-- procedure: pr_recalculate_gpa
-- purpose: recalculates and updates student gpa based on graded scores
-- parameters:
--   p_student_id in students.student_id%type
--   p_old_gpa    out students.gpa%type
--   p_new_gpa    out students.gpa%type
-- returns: old and new gpa through out parameters
-- rules: r7, r8, r9
-- ===========================================

create or replace procedure pr_recalculate_gpa (
    p_student_id in students.student_id%type,
    p_old_gpa    out students.gpa%type,
    p_new_gpa    out students.gpa%type
) is
    v_avg         number;
    v_current_gpa students.gpa%type;
begin
    -- get current stored gpa
    select gpa into v_current_gpa from students where student_id = p_student_id;
    p_old_gpa := v_current_gpa;

    -- get student average from helper function
    v_avg := fn_student_average(p_student_id);

    if v_avg is null then
        -- if student has no graded course, return current gpa and nothing changes
        p_new_gpa := v_current_gpa;
        return;
    end if;

    -- compute new gpa (r7: average/25, rounded to 2 decimals, max 4.00)
    p_new_gpa := least(round(v_avg / 25, 2), 4.00);

    -- if gpa changes, update students and log 'gpa_update'
    if nvl(p_old_gpa, -1) <> nvl(p_new_gpa, -1) then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        pr_log_action(
            p_action     => 'gpa_update',
            p_student_id => p_student_id,
            p_course_id  => null,
            p_details    => 'old gpa: ' || nvl(to_char(p_old_gpa), 'none') || ', new gpa: ' || p_new_gpa
        );
    end if;
end pr_recalculate_gpa;
/