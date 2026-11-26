-- ===================================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : [IRANZI FIDELE]  ID: [29604]
-- ===================================================

-- enable server output to see initialization messages
set serveroutput on;


-- phase 3.1: registrar_pkg specification
create or replace package registrar_pkg is
  procedure enroll_student(p_student_id in number, p_course_id in number, p_message out varchar2);
  procedure enroll_student(p_student_id in number, p_course_code in varchar2, p_message out varchar2);
  procedure record_score(p_enrollment_id in number, p_score in out number, p_message out varchar2);
  procedure recalculate_gpa(p_student_id in number, p_old_gpa out number, p_new_gpa out number);
  procedure print_session_summary;
  procedure reset_session;
end registrar_pkg;
/

-- phase 3.2, 3.3, & 3.4: registrar_pkg body
create or replace package body registrar_pkg is

  -- session state variables
  g_enrolled_count       number := 0;
  g_rejected_count       number := 0;
  g_score_saved_count    number := 0;
  g_score_rejected_count number := 0;
  g_gpa_update_count     number := 0;
  g_session_start        timestamp;
  g_current_semester     varchar2(50);

  -- phase 3.2: private logging routine
  procedure log_action(
    p_action     in varchar2,
    p_student_id in number,
    p_course_id  in number,
    p_details    in varchar2
  ) is
  begin
    insert into registrar_log (action, student_id, course_id, details)
    values (p_action, p_student_id, p_course_id, p_details);
  end log_action;

  -- phase 3.2: private eligibility check routine
  function can_enroll(p_student_id number, p_course_id number) return varchar2 is
    v_stu_status  varchar2(30);
    v_stu_count   number;
    v_crs_count   number;
    v_enroll_dup  number;
    v_seats       number;
    v_gpa         number;
    v_crs_level   number;
  begin
    select count(*) into v_stu_count from students where student_id = p_student_id;
    if v_stu_count = 0 then
      return 'STUDENT NOT FOUND';
    end if;

    select status into v_stu_status from students where student_id = p_student_id;
    if v_stu_status != reg_constants_pkg.c_status_active then
      return 'STUDENT NOT ACTIVE';
    end if;

    select count(*) into v_crs_count from courses where course_id = p_course_id;
    if v_crs_count = 0 then
      return 'COURSE NOT FOUND';
    end if;

    select count(*) into v_enroll_dup 
    from enrollments 
    where student_id = p_student_id 
      and course_id = p_course_id 
      and status = reg_constants_pkg.c_status_active;
    if v_enroll_dup > 0 then
      return 'ALREADY ENROLLED';
    end if;

    v_seats := reg_util_pkg.seats_left(p_course_id);
    if v_seats <= 0 then
      return 'COURSE FULL';
    end if;

    select 
      case when course_code like '%5__' then 500 else 100 end,
      gpa 
    into v_crs_level, v_gpa 
    from courses c
    join students s on 1=1
    where c.course_id = p_course_id and s.student_id = p_student_id;

    if v_crs_level = 500 and nvl(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 then
      return 'GPA TOO LOW';
    end if;

    return 'OK';
  end can_enroll;

  -- phase 3.3: public procedures implementation
  procedure enroll_student(p_student_id in number, p_course_id in number, p_message out varchar2) is
    v_check varchar2(50);
    v_cname varchar2(100);
    v_ccode varchar2(20);
  begin
    v_check := can_enroll(p_student_id, p_course_id);

    if v_check = 'OK' then
      insert into enrollments (student_id, course_id, status, enrollment_date)
      values (p_student_id, p_course_id, reg_constants_pkg.c_status_active, sysdate);

      select course_code, course_name into v_ccode, v_cname from courses where course_id = p_course_id;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) || ' in ' || v_ccode || ' (' || g_current_semester || ')';
      
      log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
      g_enrolled_count := g_enrolled_count + 1;
    else
      p_message := 'Rejected: ' || v_check;
      log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, p_course_id, p_message);
      g_rejected_count := g_rejected_count + 1;
    end if;
  end enroll_student;

  procedure enroll_student(p_student_id in number, p_course_code in varchar2, p_message out varchar2) is
    v_course_id number;
  begin
    begin
      select course_id into v_course_id
      from courses
      where course_code = upper(trim(p_course_code));
    exception
      when no_data_found then
        p_message := 'Rejected: COURSE NOT FOUND';
        log_action(reg_constants_pkg.c_log_enroll_rej, p_student_id, null, p_message);
        g_rejected_count := g_rejected_count + 1;
        return;
    end;

    enroll_student(p_student_id, v_course_id, p_message);
  end enroll_student;

  procedure record_score(p_enrollment_id in number, p_score in out number, p_message out varchar2) is
    v_stu_id number;
    v_crs_id number;
    v_grade  varchar2(2);
  begin
    begin
      select student_id, course_id into v_stu_id, v_crs_id
      from enrollments
      where enrollment_id = p_enrollment_id;
    exception
      when no_data_found then
        p_message := 'Rejected: Enrollment not found';
        g_score_rejected_count := g_score_rejected_count + 1;
        return;
    end;

    if p_score < reg_constants_pkg.c_score_min or p_score > reg_constants_pkg.c_score_max then
      p_message := 'Rejected: Score out of range';
      log_action(reg_constants_pkg.c_log_score_rej, v_stu_id, v_crs_id, p_message);
      g_score_rejected_count := g_score_rejected_count + 1;
    else
      p_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(p_score);

      update enrollments
      set score = p_score, grade = v_grade
      where enrollment_id = p_enrollment_id;

      p_message := 'Score saved: ' || p_score || ' (' || v_grade || ')';
      log_action(reg_constants_pkg.c_log_score, v_stu_id, v_crs_id, p_message);
      g_score_saved_count := g_score_saved_count + 1;
    end if;
  end record_score;

  procedure recalculate_gpa(p_student_id in number, p_old_gpa out number, p_new_gpa out number) is
    v_avg_score number;
  begin
    select gpa into p_old_gpa from students where student_id = p_student_id;

    select avg(score) into v_avg_score
    from enrollments
    where student_id = p_student_id
      and score is not null;

    if v_avg_score is null then
      v_avg_score := p_old_gpa * reg_constants_pkg.c_gpa_divisor;
    end if;

    p_new_gpa := least(round(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);

    update students
    set gpa = p_new_gpa
    where student_id = p_student_id;

    log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, null, 'GPA updated from ' || p_old_gpa || ' to ' || p_new_gpa);
    g_gpa_update_count := g_gpa_update_count + 1;
  end recalculate_gpa;

  procedure print_session_summary is
  begin
    dbms_output.put_line('--- Session Summary ---');
    dbms_output.put_line('Session Started At : ' || to_char(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    dbms_output.put_line('Current Semester   : ' || g_current_semester);
    dbms_output.put_line('Enrolled           : ' || g_enrolled_count);
    dbms_output.put_line('Rejected           : ' || g_rejected_count);
    dbms_output.put_line('Scores Saved       : ' || g_score_saved_count);
    dbms_output.put_line('Scores Rejected    : ' || g_score_rejected_count);
    dbms_output.put_line('GPA Updates        : ' || g_gpa_update_count);
  end print_session_summary;

  procedure reset_session is
  begin
    g_enrolled_count       := 0;
    g_rejected_count       := 0;
    g_score_saved_count    := 0;
    g_score_rejected_count := 0;
    g_gpa_update_count     := 0;
    dbms_output.put_line('Session counters reset to zero.');
  end reset_session;

begin
  -- phase 3.4: initialization section
  g_session_start := systimestamp;
  
  begin
    select distinct semester into g_current_semester 
    from courses 
    where rownum = 1;
  exception
    when others then
      g_current_semester := 'Fall 2026';
  end;

  dbms_output.put_line('registrar_pkg loaded for ' || g_current_semester);
end registrar_pkg;
/


set serveroutput on;

begin
  registrar_pkg.print_session_summary;
end;
/
