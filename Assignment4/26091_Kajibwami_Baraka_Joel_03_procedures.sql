-- ===========================================
-- FILE: 03_procedures.sql
-- PURPOSE: Create the five core Registrar procedures
-- AUTHOR: KAJIBWAMI BARAKA Joel ID: 26091
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : inserts one audit record
-- Params  : p_action IN registrar_log.action%TYPE, p_student_id IN registrar_log.student_id%TYPE,
-- p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL, p_details IN registrar_log.details%TYPE DEFAULT NULL
-- ===========================================
create or replace procedure pr_log_action (
    p_action in registrar_log.action%type,
    p_student_id in registrar_log.student_id%type,
    p_course_id in registrar_log.course_id%type default null,
    p_details in registrar_log.details%type default null
)
is
begin
    insert into registrar_log (
        log_id, action, student_id, course_id, details
    )
    values (
        registrar_log_seq.nextval,
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
end;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT NUMBER
-- ===========================================
create or replace procedure pr_round_score (
    p_score in out number
)
is
begin
    if p_score is not null then
        p_score := round(p_score * 2) / 2;
    end if;
end;
/

-- test pr_round_score
set serveroutput on;

declare
    v_score number := 87.3;
begin
    dbms_output.put_line('before rounding: ' || v_score);
    pr_round_score(v_score);
    dbms_output.put_line('after rounding: ' || v_score);
end;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : validates and registers a student in a course
-- Params  : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE, p_message OUT VARCHAR2
-- ===========================================
create or replace procedure pr_enroll_student (
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type,
    p_message out varchar2
)
is
    v_check varchar2(50);
    v_course_code courses.course_code%type;
begin
    v_check := fn_can_enroll(p_student_id, p_course_id);

    if v_check = 'OK' then
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

        insert into enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status,
            grade,
            score
        )
        values (
            enrollment_seq.nextval,
            p_student_id,
            p_course_id,
            sysdate,
            'Active',
            null,
            null
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled in course ' || v_course_code
        );

        p_message := 'Enrolled: ' ||
                     fn_student_name(p_student_id) ||
                     ' in ' || v_course_code;
    else
        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_check
        );

        p_message := 'Rejected: ' || v_check;
    end if;
exception
    when others then
        p_message := 'Enrollment error: ' || sqlerrm;
        -- no commit or rollback: transaction control belongs to the caller
end;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves an enrollment score
-- Params  : p_enrollment_id IN enrollments.enrollment_id%TYPE, p_score IN NUMBER, p_message OUT VARCHAR2
-- ===========================================
create or replace procedure pr_record_score (
    p_enrollment_id in enrollments.enrollment_id%type,
    p_score in number,
    p_message out varchar2
)
is
    v_student_id enrollments.student_id%type;
    v_course_id enrollments.course_id%type;
    v_old_score enrollments.score%type;
    v_new_score number := p_score;
    v_grade enrollments.grade%type;
    v_found boolean := true;
begin
    -- retrieve old values for audit details
    begin
        select student_id, course_id, score
        into v_student_id, v_course_id, v_old_score
        from enrollments
        where enrollment_id = p_enrollment_id;
    exception
        when no_data_found then
            v_found := false;
            v_student_id := null;
            v_course_id := null;
            v_old_score := null;
    end;

    -- reject a score outside the permitted range
    if p_score is null or p_score < 0 or p_score > 100 then
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Enrollment ID ' || p_enrollment_id ||
            ': invalid score ' || nvl(to_char(p_score), 'NULL')
        );
        p_message := 'Rejected: score must be between 0 and 100';
        return;
    end if;

    -- round to the nearest 0.5
    pr_round_score(v_new_score);

    -- update and use sql%rowcount to detect a missing enrollment
    update enrollments
    set score = v_new_score,
        grade = fn_letter_grade(v_new_score)
    where enrollment_id = p_enrollment_id;

    if sql%rowcount = 0 then
        pr_log_action(
            'SCORE_REJECTED',
            null,
            null,
            'Enrollment ID ' || p_enrollment_id || ' not found'
        );
        p_message := 'Rejected: enrollment not found';
    else
        v_grade := fn_letter_grade(v_new_score);

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || nvl(to_char(v_old_score), 'NULL') ||
            '; new score: ' || to_char(v_new_score)
        );

        p_message := 'Score saved: ' || to_char(v_new_score) ||
                     ' (' || v_grade || ')';
    end if;
end;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates and updates one student's gpa
-- Params  : p_student_id IN students.student_id%TYPE, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
-- ===========================================
create or replace procedure pr_recalculate_gpa (
    p_student_id in students.student_id%type,
    p_old_gpa out number,
    p_new_gpa out number
)
is
    v_average number;
begin
    select gpa
    into p_old_gpa
    from students
    where student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    -- do not change gpa when the student has no graded course
    if v_average is null then
        p_new_gpa := p_old_gpa;
        return;
    end if;

    p_new_gpa := least(round(v_average / 25, 2), 4.00);

    if nvl(p_old_gpa, -1) <> nvl(p_new_gpa, -1) then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            null,
            'Old GPA: ' || nvl(to_char(p_old_gpa), 'NULL') ||
            '; new GPA: ' || to_char(p_new_gpa)
        );
    end if;
exception
    when no_data_found then
        p_old_gpa := null;
        p_new_gpa := null;
end;
/
