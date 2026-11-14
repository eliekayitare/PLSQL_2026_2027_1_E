create table registrar_log (
    log_id      number primary key,
    action      varchar2(30) not null,
    student_id  number,
    course_id   number,
    details     varchar2(400),
    logged_by   varchar2(30) default user,
    logged_at   date default sysdate,
    constraint chk_registrar_log_action check (
        action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

create sequence registrar_log_seq start with 1;


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG (every other procedure logs through it)
-- Params  : p_action     IN registrar_log.action%type
--           p_student_id IN registrar_log.student_id%type
--           p_course_id  IN registrar_log.course_id%type DEFAULT NULL
--           p_details    IN registrar_log.details%type   DEFAULT NULL
-- Rules   : R8, R9 (no commit: the caller decides)
-- Author  : Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_log_action (
    p_action     in registrar_log.action%type,
    p_student_id in registrar_log.student_id%type,
    p_course_id  in registrar_log.course_id%type default null,
    p_details    in registrar_log.details%type   default null
)
is
begin
    -- logged_by (USER) and logged_at (SYSDATE) come from the column defaults
    insert into registrar_log (log_id, action, student_id, course_id, details)
    values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
end pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back
-- Params  : p_score IN OUT enrollments.score%type
-- Rules   : R5
-- Author  : Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_round_score (
    p_score in out enrollments.score%type
)
is
begin
    if p_score is not null then
        -- doubling, rounding to a whole number and halving gives steps of 0.5
        p_score := round(p_score * 2) / 2;
    end if;
end pr_round_score;
/

-- Test block for pr_round_score: 87.3 must become 87.5
set serveroutput on
declare
    v_score enrollments.score%type := 87.3;
begin
    dbms_output.put_line('Before: ' || v_score);
    pr_round_score(v_score);
    dbms_output.put_line('After : ' || v_score);
end;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student if fn_can_enroll says OK, otherwise logs the rejection
-- Params  : p_student_id IN  students.student_id%type
--           p_course_id  IN  courses.course_id%type
--           p_message    OUT VARCHAR2
-- Rules   : R1 to R4 (through fn_can_enroll), R8, R9
-- Author  : Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_enroll_student (
    p_student_id in  students.student_id%type,
    p_course_id  in  courses.course_id%type,
    p_message    out varchar2
)
is
    v_result      varchar2(50);
    v_course_code courses.course_code%type;
begin
    v_result := fn_can_enroll(p_student_id, p_course_id);

    if v_result = 'OK' then
        insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
        values (enrollment_seq.nextval, p_student_id, p_course_id, trunc(sysdate), null, null, 'Active');

        select course_code
        into   v_course_code
        from   courses
        where  course_id = p_course_id;

        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;
    else
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    end if;
exception
    when dup_val_on_index then
        -- safety net for a duplicate that slipped past fn_can_enroll
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
        p_message := 'Rejected: ALREADY ENROLLED';
end pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%type
--           p_score         IN  enrollments.score%type
--           p_message       OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- Author  : Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_record_score (
    p_enrollment_id in  enrollments.enrollment_id%type,
    p_score         in  enrollments.score%type,
    p_message       out varchar2
)
is
    v_score      enrollments.score%type;
    v_old_score  enrollments.score%type;
    v_student_id enrollments.student_id%type;
    v_course_id  enrollments.course_id%type;
    v_grade      enrollments.grade%type;
begin
    -- context for the log; aggregates return NULLs instead of NO_DATA_FOUND
    select max(student_id), max(course_id), max(score)
    into   v_student_id, v_course_id, v_old_score
    from   enrollments
    where  enrollment_id = p_enrollment_id;

    -- R5: the score must be between 0 and 100
    if p_score is null or p_score < 0 or p_score > 100 then
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
            'Enrollment ' || p_enrollment_id || ': score ' || nvl(to_char(p_score), 'NULL') || ' is outside 0 to 100');
        p_message := 'Rejected: score must be between 0 and 100';
        return;
    end if;

    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    update enrollments
    set    score = v_score,
           grade = v_grade
    where  enrollment_id = p_enrollment_id;

    -- SQL%ROWCOUNT must be read before another DML (the log insert) resets it
    if sql%rowcount = 0 then
        pr_log_action('SCORE_REJECTED', null, null, 'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
    else
        pr_log_action('SCORE', v_student_id, v_course_id,
            'Old score: ' || nvl(to_char(v_old_score), 'none') || ', new score: ' || v_score);
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    end if;
end pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from the graded scores
-- Params  : p_student_id IN  students.student_id%type
--           p_old_gpa    OUT students.gpa%type
--           p_new_gpa    OUT students.gpa%type
-- Rules   : R7, R8, R9
-- Author  : Hirwa  Imanzi Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_recalculate_gpa (
    p_student_id in  students.student_id%type,
    p_old_gpa    out students.gpa%type,
    p_new_gpa    out students.gpa%type
)
is
    v_old_gpa students.gpa%type;
    v_new_gpa students.gpa%type;
    v_average number;
begin
    select gpa
    into   v_old_gpa
    from   students
    where  student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    if v_average is null then
        -- no graded course: nothing changes
        v_new_gpa := v_old_gpa;
    else
        -- R7: average / 25, 2 decimals, never above 4.00
        v_new_gpa := least(round(v_average / 25, 2), 4);

        if v_old_gpa is null or v_new_gpa <> v_old_gpa then
            update students
            set    gpa = v_new_gpa
            where  student_id = p_student_id;

            pr_log_action('GPA_UPDATE', p_student_id, null,
                'Old GPA: ' || v_old_gpa || ', new GPA: ' || v_new_gpa);
        end if;
    end if;

    p_old_gpa := v_old_gpa;
    p_new_gpa := v_new_gpa;
exception
    when no_data_found then
        p_old_gpa := null;
        p_new_gpa := null;
end pr_recalculate_gpa;
/

set serveroutput on
declare
    v_msg varchar2(200);
    v_old number;
    v_new number;
begin
    pr_enroll_student(1010, 103, v_msg);    dbms_output.put_line(v_msg);
    pr_enroll_student(1001, 101, v_msg);    dbms_output.put_line(v_msg);
    pr_record_score(9999, 80, v_msg);       dbms_output.put_line(v_msg);
    pr_record_score(5, 105, v_msg);         dbms_output.put_line(v_msg);
    pr_recalculate_gpa(1001, v_old, v_new); dbms_output.put_line(v_old || ' -> ' || v_new);
    rollback;
end;
/
select count(*) from enrollments;
select count(*) from registrar_log;