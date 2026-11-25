-- file: 04_registrar_pkg.sql
-- phase 3: registrar_pkg specification and body (INSY 8311 - assignment 5)
--
-- package: registrar_pkg
-- purpose: enrollment, scores and gpa (r1-r9) with session state & init block
-- public:  enroll_student (2 versions), record_score, recalculate_gpa,
--          print_session_summary, reset_session
-- author:  ONDO ABESSOLO Diamant Anthony | id: 26237

create or replace package registrar_pkg as
    procedure enroll_student(
        p_student_id in  number,
        p_course_id  in  number,
        p_message    out varchar2
    );

    procedure enroll_student(
        p_student_id  in  number,
        p_course_code in  varchar2,
        p_message     out varchar2
    );

    procedure record_score(
        p_enrollment_id in  number,
        p_score         in  number,
        p_message       out varchar2
    );

    procedure recalculate_gpa(
        p_student_id in  number,
        p_message    out varchar2,
        p_old_gpa    out number,
        p_new_gpa    out number
    );

    procedure print_session_summary;

    procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg as
    -- private session state variables and initialization values
    g_enrolled_cnt        pls_integer := 0;
    g_enroll_rejected_cnt pls_integer := 0;
    g_scores_saved_cnt    pls_integer := 0;
    g_scores_rejected_cnt pls_integer := 0;
    g_gpa_updated_cnt     pls_integer := 0;
    g_session_start       timestamp with time zone;
    g_current_semester    courses.semester%type;

    -- routine: log_action (private)
    -- purpose: writes one audit entry to registrar_log without commit or rollback
    -- params:  p_action, p_student_id, p_course_id, p_details
    -- rules:   r8, r9, reg_constants_pkg action constants
    procedure log_action(
        p_action     in varchar2,
        p_student_id in number,
        p_course_id  in number,
        p_details    in varchar2
    ) is
    begin
        insert into registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        ) values (
            registrar_log_seq.nextval,
            p_action,
            p_student_id,
            p_course_id,
            substr(p_details, 1, 400),
            user,
            sysdate
        );
    end log_action;

    -- routine: is_500_level_course (private)
    -- purpose: checks whether a course code has a 500-level course number
    -- params:  p_course_code (in varchar2)
    -- rules:   r4 (e.g. cs501 -> 500..599)
    function is_500_level_course(p_course_code in varchar2) return boolean is
        v_digits varchar2(20);
        v_num    number;
    begin
        if p_course_code is null then
            return false;
        end if;

        v_digits := regexp_substr(p_course_code, '[0-9]+');
        if v_digits is null then
            return false;
        end if;

        v_num := to_number(v_digits);
        return (v_num >= 500 and v_num < 600);
    exception
        when value_error then
            return false;
    end is_500_level_course;

    -- routine: can_enroll (private)
    -- purpose: checks enrollment rules in order and returns 'OK' or first failure
    -- params:  p_student_id (in number), p_course_id (in number)
    -- rules:   r1, r2, r3, r4 via reg_constants_pkg and reg_util_pkg.seats_left
    function can_enroll(
        p_student_id in number,
        p_course_id  in number
    ) return varchar2 is
        v_student_status students.status%type;
        v_student_gpa    students.gpa%type;
        v_course_code    courses.course_code%type;
        v_seats_left     number;
        v_dup_cnt        number := 0;
    begin
        -- step 1: student existence
        begin
            select status, nvl(gpa, 0)
              into v_student_status, v_student_gpa
              from students
             where student_id = p_student_id;
        exception
            when no_data_found then
                return 'STUDENT NOT FOUND';
        end;

        -- step 2: student status (r1)
        if nvl(v_student_status, '~') <> reg_constants_pkg.c_status_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        -- step 3: course existence
        begin
            select course_code
              into v_course_code
              from courses
             where course_id = p_course_id;
        exception
            when no_data_found then
                return 'COURSE NOT FOUND';
        end;

        -- step 4: duplicate enrollment check (r2)
        select count(*)
          into v_dup_cnt
          from enrollments
         where student_id = p_student_id
           and course_id = p_course_id;

        if v_dup_cnt > 0 then
            return 'ALREADY ENROLLED';
        end if;

        -- step 5: seat availability check (r3)
        v_seats_left := reg_util_pkg.seats_left(p_course_id);
        if v_seats_left is null or v_seats_left <= 0 then
            return 'COURSE FULL';
        end if;

        -- step 6: 500-level minimum gpa check (r4)
        if is_500_level_course(v_course_code)
           and v_student_gpa < reg_constants_pkg.c_min_gpa_500_level then
            return 'GPA TOO LOW';
        end if;

        return 'OK';
    end can_enroll;

    -- routine: enroll_student (by course_id)
    -- purpose: validates and records an enrollment by course id
    -- params:  p_student_id (in), p_course_id (in), p_message (out)
    -- rules:   r1, r2, r3, r4, r8, r9
    procedure enroll_student(
        p_student_id in  number,
        p_course_id  in  number,
        p_message    out varchar2
    ) is
        v_check       varchar2(100);
        v_course_code courses.course_code%type;
        v_semester    courses.semester%type;
        v_stu_name    varchar2(150);
        v_next_id     number;
    begin
        v_check := can_enroll(p_student_id, p_course_id);

        if v_check <> 'OK' then
            p_message := 'Rejected: ' || v_check;
            g_enroll_rejected_cnt := g_enroll_rejected_cnt + 1;
            log_action(
                p_action     => reg_constants_pkg.c_action_enroll_rejected,
                p_student_id => p_student_id,
                p_course_id  => p_course_id,
                p_details    => p_message
            );
            return;
        end if;

        select course_code, nvl(semester, g_current_semester)
          into v_course_code, v_semester
          from courses
         where course_id = p_course_id;

        select nvl(max(enrollment_id), 0) + 1
          into v_next_id
          from enrollments;

        insert into enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        ) values (
            v_next_id,
            p_student_id,
            p_course_id,
            sysdate,
            null,
            null,
            reg_constants_pkg.c_status_active
        );

        v_stu_name := reg_util_pkg.student_name(p_student_id);
        p_message := 'Enrolled: ' || v_stu_name || ' in ' || v_course_code || ' (' || v_semester || ')';
        g_enrolled_cnt := g_enrolled_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_action_enroll,
            p_student_id => p_student_id,
            p_course_id  => p_course_id,
            p_details    => p_message
        );
    end enroll_student;

    -- routine: enroll_student (by course_code)
    -- purpose: resolves course_code to course_id and delegates to id version
    -- params:  p_student_id (in), p_course_code (in), p_message (out)
    -- rules:   r1, r2, r3, r4, r8, r9
    procedure enroll_student(
        p_student_id  in  number,
        p_course_code in  varchar2,
        p_message     out varchar2
    ) is
        v_course_id courses.course_id%type;
    begin
        begin
            select course_id
              into v_course_id
              from courses
             where upper(trim(course_code)) = upper(trim(p_course_code));
        exception
            when no_data_found then
                p_message := 'Rejected: COURSE NOT FOUND';
                g_enroll_rejected_cnt := g_enroll_rejected_cnt + 1;
                log_action(
                    p_action     => reg_constants_pkg.c_action_enroll_rejected,
                    p_student_id => p_student_id,
                    p_course_id  => null,
                    p_details    => p_message || ' (' || nvl(p_course_code, 'NULL') || ')'
                );
                return;
        end;

        enroll_student(
            p_student_id => p_student_id,
            p_course_id  => v_course_id,
            p_message    => p_message
        );
    end enroll_student;

    -- routine: record_score
    -- purpose: validates range, rounds score, derives grade, and updates enrollment
    -- params:  p_enrollment_id (in), p_score (in), p_message (out)
    -- rules:   r5, r6, r8, r9
    procedure record_score(
        p_enrollment_id in  number,
        p_score         in  number,
        p_message       out varchar2
    ) is
        v_student_id enrollments.student_id%type;
        v_course_id  enrollments.course_id%type;
        v_old_score  enrollments.score%type;
        v_old_grade  enrollments.grade%type;
        v_new_score  number;
        v_new_grade  varchar2(2);
    begin
        begin
            select student_id, course_id, score, grade
              into v_student_id, v_course_id, v_old_score, v_old_grade
              from enrollments
             where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
                log_action(
                    p_action     => reg_constants_pkg.c_action_score_rejected,
                    p_student_id => null,
                    p_course_id  => null,
                    p_details    => p_message || ' (enrollment_id=' || nvl(to_char(p_enrollment_id), 'NULL') || ')'
                );
                return;
        end;

        if p_score is null
           or p_score < reg_constants_pkg.c_score_min
           or p_score > reg_constants_pkg.c_score_max then
            p_message := 'Rejected: INVALID SCORE';
            g_scores_rejected_cnt := g_scores_rejected_cnt + 1;
            log_action(
                p_action     => reg_constants_pkg.c_action_score_rejected,
                p_student_id => v_student_id,
                p_course_id  => v_course_id,
                p_details    => p_message || ' (score=' || nvl(to_char(p_score), 'NULL') || ', enrollment_id=' || p_enrollment_id || ')'
            );
            return;
        end if;

        v_new_score := reg_util_pkg.round_score(p_score);
        v_new_grade := reg_util_pkg.letter_grade(v_new_score);

        update enrollments
           set score = v_new_score,
               grade = v_new_grade
         where enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' ||
                     trim(to_char(v_new_score, 'FM990.0')) ||
                     ' (' || v_new_grade || ')';
        g_scores_saved_cnt := g_scores_saved_cnt + 1;

        log_action(
            p_action     => reg_constants_pkg.c_action_score,
            p_student_id => v_student_id,
            p_course_id  => v_course_id,
            p_details    => 'Enrollment ' || p_enrollment_id ||
                            ': score ' || nvl(to_char(v_old_score), 'NULL') || ' -> ' || v_new_score ||
                            ', grade ' || nvl(v_old_grade, 'NULL') || ' -> ' || v_new_grade
        );
    end record_score;

    -- routine: recalculate_gpa
    -- purpose: recalculates gpa from graded scores when at least one graded course exists
    -- params:  p_student_id (in), p_message (out), p_old_gpa (out), p_new_gpa (out)
    -- rules:   r7, r8, r9
    procedure recalculate_gpa(
        p_student_id in  number,
        p_message    out varchar2,
        p_old_gpa    out number,
        p_new_gpa    out number
    ) is
        v_avg_score  number;
        v_graded_cnt number := 0;
        v_raw_gpa    number;
    begin
        begin
            select gpa
              into p_old_gpa
              from students
             where student_id = p_student_id;
        exception
            when no_data_found then
                p_old_gpa := null;
                p_new_gpa := null;
                p_message := 'Rejected: STUDENT NOT FOUND';
                return;
        end;

        select count(score), avg(score)
          into v_graded_cnt, v_avg_score
          from enrollments
         where student_id = p_student_id
           and score is not null;

        if v_graded_cnt = 0 or v_avg_score is null then
            p_new_gpa := p_old_gpa;
            p_message := 'No graded courses; GPA unchanged (' ||
                         nvl(to_char(p_old_gpa, 'FM990.00'), 'NULL') || ')';
            return;
        end if;

        v_raw_gpa := v_avg_score / reg_constants_pkg.c_gpa_divisor;
        if v_raw_gpa > reg_constants_pkg.c_gpa_max then
            v_raw_gpa := reg_constants_pkg.c_gpa_max;
        end if;
        p_new_gpa := round(v_raw_gpa, 2);

        update students
           set gpa = p_new_gpa
         where student_id = p_student_id;

        g_gpa_updated_cnt := g_gpa_updated_cnt + 1;
        p_message := 'GPA updated: ' ||
                     nvl(to_char(p_old_gpa, 'FM990.00'), 'NULL') ||
                     ' -> ' ||
                     to_char(p_new_gpa, 'FM990.00');

        log_action(
            p_action     => reg_constants_pkg.c_action_gpa_update,
            p_student_id => p_student_id,
            p_course_id  => null,
            p_details    => p_message || ' (graded_courses=' || v_graded_cnt || ')'
        );
    end recalculate_gpa;

    -- routine: print_session_summary
    -- purpose: prints session start time and current session counters
    -- params:  none
    -- rules:   read-only display, no database changes
    procedure print_session_summary is
    begin
        dbms_output.put_line('--- registrar_pkg session summary ---');
        dbms_output.put_line('session started : ' || to_char(g_session_start, 'YYYY-MM-DD HH24:MI:SS TZR'));
        dbms_output.put_line('semester        : ' || nvl(g_current_semester, 'N/A'));
        dbms_output.put_line('Enrolled ' || g_enrolled_cnt ||
                             ', Rejected ' || g_enroll_rejected_cnt ||
                             ', Scores saved ' || g_scores_saved_cnt ||
                             ', Scores rejected ' || g_scores_rejected_cnt ||
                             ', GPA updates ' || g_gpa_updated_cnt);
    end print_session_summary;

    -- routine: reset_session
    -- purpose: resets session counters back to zero
    -- params:  none
    -- rules:   session state reset only
    procedure reset_session is
    begin
        g_enrolled_cnt        := 0;
        g_enroll_rejected_cnt := 0;
        g_scores_saved_cnt    := 0;
        g_scores_rejected_cnt := 0;
        g_gpa_updated_cnt     := 0;
    end reset_session;

begin
    -- runs once per session when registrar_pkg is first referenced
    g_session_start := systimestamp;

    begin
        select semester
          into g_current_semester
          from (
              select semester
                from courses
               where semester is not null
               order by course_id desc
          )
         where rownum = 1;
    exception
        when no_data_found then
            g_current_semester := 'Unknown';
    end;

    dbms_output.put_line('registrar_pkg loaded for ' || g_current_semester);
end registrar_pkg;
/