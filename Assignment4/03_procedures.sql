set serveroutput on;

-- =========================================================================
-- PHASE 2: CORE PROCEDURES (`03_procedures.sql`)
-- =========================================================================

-- =========================================================================
-- 1. PROCEDURE: pr_log_action
-- Purpose : Writes an entry to the REGISTRAR_LOG table (Rule R8)
-- Params  : p_action     IN VARCHAR2
--           p_student_id IN NUMBER
--           p_course_id  IN NUMBER
--           p_details    IN VARCHAR2
-- Rules   : R8
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_log_action (
    p_action     in varchar2,
    p_student_id in number,
    p_course_id  in number,
    p_details    in varchar2
) is
begin
    insert into registrar_log (
        action,
        student_id,
        course_id,
        details
    ) values (
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
end pr_log_action;
/


-- =========================================================================
-- 2. PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student into a course following rules R1, R2, R3, R4, R8
-- Params  : p_student_id IN NUMBER
--           p_course_id  IN NUMBER
-- Rules   : R1, R2, R3, R4, R8
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_enroll_student (
    p_student_id in number,
    p_course_id  in number
) is
    v_status       students.status%type;
    v_existing     number;
    v_seats_left   number;
    v_course_code  courses.course_code%type;
    v_gpa          students.gpa%type;
    v_first_digit  varchar2(1);
begin
    --check if student status is 'Active' (Rule R1)
    begin
        select status, gpa into v_status, v_gpa
        from students
        where student_id = p_student_id;
    exception
        when no_data_found then
            pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Student ID does not exist.');
            raise_application_error(-20001, 'Error: Student does not exist.');
    end;

    if v_status != 'Active' then
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Enrollment rejected: Student status is not Active.');
        raise_application_error(-20002, 'Error: Only Active students may enroll.');
    end if;

    --check if student is already enrolled in the course (Rule R2)
    select count(*) into v_existing
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_existing > 0 then
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Enrollment rejected: Student already enrolled in this course.');
        raise_application_error(-20003, 'Error: Student cannot be enrolled twice in the same course.');
    end if;

    --check course capacity and seats left (Rule R3)
    select course_code into v_course_code
    from courses
    where course_id = p_course_id;

    v_seats_left := fn_seats_left(p_course_id);
    if v_seats_left <= 0 then
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Enrollment rejected: Course is at full capacity.');
        raise_application_error(-20004, 'Error: Course has exceeded its max student capacity.');
    end if;

    --check GPA requirement for 500-level courses (Rule R4)
    v_first_digit := substr(regexp_replace(v_course_code, '[^0-9]', ''), 1, 1);
    
    if v_first_digit = '5' then
        if nvl(v_gpa, 0) < 3.0 then
            pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Enrollment rejected: 500-level course requires minimum GPA of 3.0.');
            raise_application_error(-20005, 'Error: 500-level courses require a GPA of at least 3.0.');
        end if;
    end if;

    --if all validations pass, perform enrollment and log success (Rule R8)
    insert into enrollments (enrollment_id, student_id, course_id, status)
    values (
        (select nvl(max(enrollment_id), 0) + 1 from enrollments),
        p_student_id,
        p_course_id,
        'Active'
    );

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Successfully enrolled student in course ' || v_course_code);
    dbms_output.put_line('Success: Student ' || p_student_id || ' enrolled in course ' || v_course_code);

exception
    when others then
        if sqlcode between -20999 and -20000 then
            raise;
        else
            pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Unexpected error: ' || sqlerrm);
            raise_application_error(-20006, 'Unexpected error during enrollment: ' || sqlerrm);
        end if;
end pr_enroll_student;
/


-- =========================================================================
-- 3. PROCEDURE: pr_update_score
-- Purpose : Updates score for an enrollment, applies rounding and logs (Rule R5, R8)
-- Params  : p_student_id IN NUMBER
--           p_course_id  IN NUMBER
--           p_score      IN NUMBER
-- Rules   : R5, R8
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_update_score (
    p_student_id in number,
    p_course_id  in number,
    p_score      in number
) is
    v_rounded_score number;
    v_exists        number;
begin
    --validate score range between 0 and 100 of Rule R5
    if p_score is null or p_score < 0 or p_score > 100 then
        pr_log_action('SCORE_REJECTED', p_student_id, p_course_id, 'Score rejected: Score must be between 0 and 100.');
        raise_application_error(-20007, 'Error: Score must be between 0 and 100.');
    end if;

    --verify enrollment exists
    select count(*) into v_exists
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_exists = 0 then
        pr_log_action('SCORE_REJECTED', p_student_id, p_course_id, 'Score rejected: Enrollment record not found.');
        raise_application_error(-20008, 'Error: Student is not enrolled in this course.');
    end if;

    --round score to nearest 0.5 of Rule R5
    v_rounded_score := fn_round_score(p_score);

    --update enrollment score
    update enrollments
    set score = v_rounded_score
    where student_id = p_student_id
      and course_id = p_course_id;

    -- 5. Log score update (Rule R8)
    pr_log_action('SCORE', p_student_id, p_course_id, 'Score updated to ' || v_rounded_score);
    dbms_output.put_line('Success: Score updated to ' || v_rounded_score || ' for student ' || p_student_id);

exception
    when others then
        if sqlcode between -20999 and -20000 then
            raise;
        else
            raise_application_error(-20009, 'Unexpected error updating score: ' || sqlerrm);
        end if;
end pr_update_score;
/


-- =========================================================================
-- 4. PROCEDURE: pr_refresh_gpa
-- Purpose : Recalculates student GPA using fn_calculate_gpa and updates students table (Rule R7, R8)
-- Params  : p_student_id IN NUMBER
-- Rules   : R7, R8
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_refresh_gpa (
    p_student_id in number
) is
    v_new_gpa   students.gpa%type;
    v_old_gpa   students.gpa%type;
begin
    select gpa into v_old_gpa
    from students
    where student_id = p_student_id;

    v_new_gpa := fn_calculate_gpa(p_student_id);

    update students
    set gpa = v_new_gpa
    where student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, null, 'GPA refreshed from ' || v_old_gpa || ' to ' || v_new_gpa);
    dbms_output.put_line('Success: GPA refreshed for student ' || p_student_id || ' to ' || v_new_gpa);

exception
    when no_data_found then
        raise_application_error(-20010, 'Error: Student ID not found when refreshing GPA.');
    when others then
        if sqlcode between -20999 and -20000 then
            raise;
        else
            raise_application_error(-20011, 'Unexpected error refreshing GPA: ' || sqlerrm);
        end if;
end pr_refresh_gpa;
/