-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9) with session counters
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Private : can_enroll, log_action, the five session counters,
--           the session start time and the current semester
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace package registrar_pkg
as
    procedure enroll_student (p_student_id in number,
                              p_course_id  in number,
                              p_message    out varchar2);

    procedure enroll_student (p_student_id  in number,
                              p_course_code in varchar2,
                              p_message     out varchar2);

    procedure record_score (p_enrollment_id in number,
                            p_score         in number,
                            p_message       out varchar2);

    procedure recalculate_gpa (p_student_id in number,
                               p_old_gpa    out number,
                               p_new_gpa    out number);

    procedure print_session_summary;

    procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg
as
    -- private session state: lives as long as the database session lives
    g_session_start   timestamp;
    g_semester        courses.semester%type;
    g_enrolled        number := 0;
    g_rejected        number := 0;
    g_scores_saved    number := 0;
    g_scores_rejected number := 0;
    g_gpa_updates     number := 0;

    -- -------------------------------------------
    -- log_action (private)
    -- Purpose : writes one row to REGISTRAR_LOG
    -- Params  : p_action IN, p_student_id IN, p_course_id IN (default NULL),
    --           p_details IN (default NULL)
    -- Rules   : R8, R9 (no commit: the caller decides)
    -- -------------------------------------------
    procedure log_action (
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
    end log_action;

    -- -------------------------------------------
    -- can_enroll (private)
    -- Purpose : returns 'OK' or the first enrollment rule that fails
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Returns : VARCHAR2: 'OK', 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
    --           'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
    -- Rules   : R1, R2, R3, R4
    -- -------------------------------------------
    function can_enroll (p_student_id in number,
                         p_course_id  in number) return varchar2
    is
        v_status students.status%type;
        v_gpa    students.gpa%type;
        v_code   courses.course_code%type;
        v_exists number;
    begin
        begin
            select status, gpa
            into   v_status, v_gpa
            from   students
            where  student_id = p_student_id;
        exception
            when no_data_found then
                return 'STUDENT NOT FOUND';
        end;

        -- R1
        if v_status is null or v_status <> reg_constants_pkg.c_student_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        begin
            select course_code
            into   v_code
            from   courses
            where  course_id = p_course_id;
        exception
            when no_data_found then
                return 'COURSE NOT FOUND';
        end;

        -- R2
        select count(*)
        into   v_exists
        from   enrollments
        where  student_id = p_student_id
        and    course_id  = p_course_id;

        if v_exists > 0 then
            return 'ALREADY ENROLLED';
        end if;

        -- R3 (p_course_id is a NUMBER, so this calls seats_left version 1)
        if reg_util_pkg.seats_left(p_course_id) <= 0 then
            return 'COURSE FULL';
        end if;

        -- R4: first digit found in the course code decides the level
        if regexp_substr(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level_digit
           and v_gpa < reg_constants_pkg.c_min_gpa_level5 then
            return 'GPA TOO LOW';
        end if;

        return 'OK';
    end can_enroll;

    -- -------------------------------------------
    -- enroll_student, version 1 (public)
    -- Purpose : enrolls a student by course ID, or logs the rejection
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R1-R4 (through can_enroll), R8, R9
    -- -------------------------------------------
    procedure enroll_student (p_student_id in number,
                              p_course_id  in number,
                              p_message    out varchar2)
    is
        v_result varchar2(50);
        v_code   courses.course_code%type;
    begin
        v_result := can_enroll(p_student_id, p_course_id);

        if v_result = 'OK' then
            insert into enrollments
                (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
            values
                (enrollment_seq.nextval, p_student_id, p_course_id, trunc(sysdate), null, null,
                 reg_constants_pkg.c_enrollment_active);

            select course_code
            into   v_code
            from   courses
            where  course_id = p_course_id;

            log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, 'Enrolled in ' || v_code);
            g_enrolled := g_enrolled + 1;
            p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                          || ' in ' || v_code || ' (' || g_semester || ')';
        else
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_result);
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ' || v_result;
        end if;
    exception
        when dup_val_on_index then
            -- safety net for a duplicate that slipped past can_enroll
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, 'ALREADY ENROLLED');
            g_rejected := g_rejected + 1;
            p_message  := 'Rejected: ALREADY ENROLLED';
    end enroll_student;

    -- -------------------------------------------
    -- enroll_student, version 2 (public)
    -- Purpose : finds the course ID from the course code, then calls version 1
    --           so the enrollment logic exists only once
    -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    -- Rules   : same as version 1
    -- -------------------------------------------
    procedure enroll_student (p_student_id  in number,
                              p_course_code in varchar2,
                              p_message     out varchar2)
    is
        v_course_id courses.course_id%type;
    begin
        begin
            select course_id
            into   v_course_id
            from   courses
            where  course_code = p_course_code;
        exception
            when no_data_found then
                log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, null,
                           'COURSE NOT FOUND: ' || p_course_code);
                g_rejected := g_rejected + 1;
                p_message  := 'Rejected: COURSE NOT FOUND';
                return;
        end;

        -- v_course_id is a NUMBER, so this resolves to version 1
        enroll_student(p_student_id, v_course_id, p_message);
    end enroll_student;

    -- -------------------------------------------
    -- record_score (public)
    -- Purpose : validates, rounds and saves a score and its letter grade
    -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R5, R6, R8, R9
    -- -------------------------------------------
    procedure record_score (p_enrollment_id in number,
                            p_score         in number,
                            p_message       out varchar2)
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

        -- R5: the score must be inside the allowed range
        if p_score is null
           or p_score < reg_constants_pkg.c_min_score
           or p_score > reg_constants_pkg.c_max_score then
            log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                'Enrollment ' || p_enrollment_id || ': score ' || nvl(to_char(p_score), 'NULL')
                || ' is outside ' || reg_constants_pkg.c_min_score || ' to ' || reg_constants_pkg.c_max_score);
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_min_score
                         || ' and ' || reg_constants_pkg.c_max_score;
            return;
        end if;

        v_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_score);

        update enrollments
        set    score = v_score,
               grade = v_grade
        where  enrollment_id = p_enrollment_id;

        -- SQL%ROWCOUNT is read before the log insert resets it
        if sql%rowcount = 0 then
            log_action(reg_constants_pkg.c_act_score_rejected, null, null,
                       'Enrollment ' || p_enrollment_id || ' not found');
            g_scores_rejected := g_scores_rejected + 1;
            p_message := 'Rejected: enrollment not found';
        else
            log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                       'Old score: ' || nvl(to_char(v_old_score), 'none') || ', new score: ' || v_score);
            g_scores_saved := g_scores_saved + 1;
            p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
        end if;
    end record_score;

    -- -------------------------------------------
    -- recalculate_gpa (public)
    -- Purpose : recalculates a student's GPA from the graded scores
    -- Params  : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    -- Rules   : R7, R8, R9
    -- -------------------------------------------
    procedure recalculate_gpa (p_student_id in number,
                               p_old_gpa    out number,
                               p_new_gpa    out number)
    is
        v_old    students.gpa%type;
        v_new    students.gpa%type;
        v_avg    number;
        v_graded number;
    begin
        select gpa
        into   v_old
        from   students
        where  student_id = p_student_id;

        select avg(score), count(score)
        into   v_avg, v_graded
        from   enrollments
        where  student_id = p_student_id;

        if v_graded = 0 then
            -- nothing graded: the GPA stays as it is
            v_new := v_old;
        else
            v_new := least(round(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                           reg_constants_pkg.c_gpa_max);

            if v_old is null or v_new <> v_old then
                update students
                set    gpa = v_new
                where  student_id = p_student_id;

                log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, null,
                           'Old GPA: ' || v_old || ', new GPA: ' || v_new);
                g_gpa_updates := g_gpa_updates + 1;
            end if;
        end if;

        p_old_gpa := v_old;
        p_new_gpa := v_new;
    exception
        when no_data_found then
            p_old_gpa := null;
            p_new_gpa := null;
    end recalculate_gpa;

    -- -------------------------------------------
    -- print_session_summary (public)
    -- Purpose : prints the session counters and the time the session started
    -- Params  : none
    -- Rules   : none (reads package state only)
    -- -------------------------------------------
    procedure print_session_summary
    is
    begin
        dbms_output.put_line('===== Registrar session summary =====');
        dbms_output.put_line('Session started   : ' || to_char(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        dbms_output.put_line('Semester          : ' || g_semester);
        dbms_output.put_line('Students enrolled : ' || g_enrolled);
        dbms_output.put_line('Enrollments rejected : ' || g_rejected);
        dbms_output.put_line('Scores saved      : ' || g_scores_saved);
        dbms_output.put_line('Scores rejected   : ' || g_scores_rejected);
        dbms_output.put_line('GPAs updated      : ' || g_gpa_updates);
    end print_session_summary;

    -- -------------------------------------------
    -- reset_session (public)
    -- Purpose : sets the five counters back to zero (the start time is kept)
    -- Params  : none
    -- Rules   : none
    -- -------------------------------------------
    procedure reset_session
    is
    begin
        g_enrolled        := 0;
        g_rejected        := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    end reset_session;

-- initialization section: runs once per session, on the first reference to the package
begin
    g_session_start := systimestamp;

    -- all courses carry the same semester in the lab data, so max() returns it
    select max(semester)
    into   g_semester
    from   courses;

    dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/

set serveroutput on
declare
    v_msg varchar2(200);
    v_old number;
    v_new number;
begin
    registrar_pkg.enroll_student(1010, 103, v_msg);       dbms_output.put_line(v_msg);
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);   dbms_output.put_line(v_msg);
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);   dbms_output.put_line(v_msg);
    registrar_pkg.record_score(5, 105, v_msg);            dbms_output.put_line(v_msg);
    registrar_pkg.record_score(9999, 80, v_msg);          dbms_output.put_line(v_msg);
    registrar_pkg.recalculate_gpa(1001, v_old, v_new);    dbms_output.put_line(v_old || ' -> ' || v_new);
    registrar_pkg.print_session_summary;
    rollback;
end;
/
select count(*) from enrollments;
select count(*) from registrar_log;

select object_name, object_type, status
from   user_objects
where  object_name like '%PKG'
order by object_name, object_type;