set serveroutput on;
set define off;

-- =========================================================================
-- PHASE 2: CORE PROCEDURES (`03_procedures.sql`)
-- Author : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================

-- -------------------------------------------------------------------------
-- 2.1: pr_log_action
-- -------------------------------------------------------------------------
create or replace procedure pr_log_action (
    p_action     in varchar2,
    p_student_id in number,
    p_course_id  in number   default null,
    p_details    in varchar2 default null
) is
begin
    insert into registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
    values (
        registrar_log_seq.nextval,
        upper(p_action),
        p_student_id,
        p_course_id,
        p_details,
        user,
        sysdate
    );
exception
    when others then
        raise_application_error(-20001, 'Error logging action: ' || sqlerrm);
end pr_log_action;
/

-- -------------------------------------------------------------------------
-- 2.2: pr_round_score
-- -------------------------------------------------------------------------
create or replace procedure pr_round_score (
    p_score in out number
) is
begin
    if p_score is not null then
        p_score := round(p_score * 2) / 2;
    end if;
end pr_round_score;
/

-- -------------------------------------------------------------------------
-- 2.3: pr_enroll_student
-- -------------------------------------------------------------------------
create or replace procedure pr_enroll_student (
    p_student_id in  number,
    p_course_id  in  number,
    p_message    out varchar2
) is
    v_check       varchar2(100);
    v_course_code courses.course_code%type;
    v_stu_name    varchar2(200);
begin
    v_check := fn_can_enroll(p_student_id, p_course_id);

    if v_check = 'OK' then
        select course_code into v_course_code from courses where course_id = p_course_id;
        v_stu_name := fn_student_name(p_student_id);

        insert into enrollments (enrollment_id, student_id, course_id, status)
        values (
            (select nvl(max(enrollment_id), 0) + 1 from enrollments),
            p_student_id,
            p_course_id,
            'Active'
        );

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in course ' || v_course_code);
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code;
    else
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Rejected: ' || v_check);
        p_message := 'Rejected: ' || v_check;
    end if;
exception
    when others then
        p_message := 'Error during enrollment: ' || sqlerrm;
        raise_application_error(-20006, p_message);
end pr_enroll_student;
/

-- -------------------------------------------------------------------------
-- 2.4: pr_record_score
-- -------------------------------------------------------------------------
create or replace procedure pr_record_score (
    p_enrollment_id in number,
    p_score         in number,
    p_message       out varchar2
) is
    v_old_score   enrollments.score%type;
    v_rounded     number := p_score;
    v_grade       varchar2(5);
    v_student_id  enrollments.student_id%type;
    v_course_id   enrollments.course_id%type;
begin
    if p_score < 0 or p_score > 100 then
        --find student and course for logging rejection if enrollment exists
        begin
            select student_id, course_id into v_student_id, v_course_id
            from enrollments where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then v_student_id := null; v_course_id := null;
        end;
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' out of range (0-100)');
        p_message := 'Rejected, score out of range';
        return;
    end if;

    pr_round_score(v_rounded);
    v_grade := fn_letter_grade(v_rounded);

    select student_id, course_id, score
    into v_student_id, v_course_id, v_old_score
    from enrollments
    where enrollment_id = p_enrollment_id;

    update enrollments
    set score = v_rounded,
        grade = v_grade
    where enrollment_id = p_enrollment_id;

    if sql%rowcount = 0 then
        pr_log_action('SCORE_REJECTED', null, null, 'Enrollment ID ' || p_enrollment_id || ' not found');
        p_message := 'Rejected, enrollment not found';
    else
        pr_log_action('SCORE', v_student_id, v_course_id, 'Score updated from ' || nvl(to_char(v_old_score), 'NULL') || ' to ' || v_rounded);
        p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
    end if;
exception
    when no_data_found then
        pr_log_action('SCORE_REJECTED', null, null, 'Enrollment ID ' || p_enrollment_id || ' not found');
        p_message := 'Rejected, enrollment not found';
    when others then
        raise_application_error(-20007, 'Unexpected error recording score: ' || sqlerrm);
end pr_record_score;
/

-- -------------------------------------------------------------------------
-- 2.5: pr_recalculate_gpa
-- -------------------------------------------------------------------------
create or replace procedure pr_recalculate_gpa (
    p_student_id in  number,
    p_old_gpa    out number,
    p_new_gpa    out number
) is
    v_calc_avg number;
begin
    select gpa into p_old_gpa from students where student_id = p_student_id;
    v_calc_avg := fn_student_average(p_student_id);

    if v_calc_avg is null then
        p_new_gpa := p_old_gpa;
        return;
    end if;

    --rule R7: GPA conversion formula (e.g., average / 25 or scale)
    p_new_gpa := round(v_calc_avg / 25, 2);

    if nvl(p_old_gpa, -1) <> p_new_gpa then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, null, 'GPA updated from ' || nvl(to_char(p_old_gpa), 'NULL') || ' to ' || p_new_gpa);
    end if;
exception
    when no_data_found then
        raise_application_error(-20008, 'Student ID ' || p_student_id || ' not found for GPA recalculation.');
    when others then
        raise_application_error(-20009, 'Error recalculating GPA: ' || sqlerrm);
end pr_recalculate_gpa;
/