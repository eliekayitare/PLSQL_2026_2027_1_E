--packages
-- fn_today function 

create or replace function fn_today return date is
    v_val settings.setting_value%type;
begin
    select setting_value into v_val from settings where setting_name = 'CURRENT_DATE';
    return to_date(v_val, 'YYYY-MM-DD');

exception
when no_data_found then
raise_application_error(-20003, 'Setting CURRENT_DATE is missing');
end;
/

--student_pkg
create or replace package student_pkg is
e_not_student exception;
pragma exception_init(e_not_student, -20020);

    procedure my_deadlines (p_username in varchar2, p_days in number default 7);
    procedure my_progress (p_username in varchar2);
    procedure my_reminders (p_username in varchar2);
    procedure request_support(p_username in varchar2, p_module in varchar2, p_presentation in varchar2, p_reason in varchar2);
end student_pkg;
/

create or replace package body student_pkg is

procedure start_student(p_username in varchar2, p_id_student out number) is
begin
session_pkg.set_user(p_username);

if session_pkg.get_role <> 'STUDENT' then
raise_application_error(-20020, upper(p_username) || ' is not a student: only students can use student_pkg');
end if;

select id_student into p_id_student from students
where user_id = session_pkg.get_user_id;
 end start_student;

procedure my_deadlines(p_username in varchar2, p_days in number default 7) is
        v_id    number;
        v_today date := fn_today;
        v_count number := 0;

cursor c_due(cp_id number) is
    select a.code_module || '-' || a.code_presentation as course, a.id_assessment, a.assessment_type, a.weight, a.due_date,
         (select count(*) from submissions s
        where s.registration_id = r.registration_id and s.id_assessment = a.id_assessment and s.submitted_date <= v_today) as submitted
        from registration r
        join assessments a on a.code_module = r.code_module and a.code_presentation = r.code_presentation
    where r.id_student = cp_id 
and (r.date_unregistration is null or r.date_unregistration > v_today)
and a.due_date between v_today and v_today + p_days
    order by a.due_date;

 begin
        start_student(p_username, v_id);

        dbms_output.put_line('Deadlines for ' || upper(p_username) || ' in the next ' || p_days ||
                             ' days (today = ' || to_char(v_today, 'DD-MON-YYYY') || ')');
        dbms_output.put_line(rpad('-', 80, '-'));

        for d in c_due(v_id) loop
            v_count := v_count + 1;
            dbms_output.put_line(
                rpad(d.course, 12) ||
                lpad(d.id_assessment, 8) ||
                rpad('  ' || d.assessment_type, 8) ||
                lpad(d.weight, 5) ||
                '  ' || to_char(d.due_date, 'DD-MON-YYYY') || '  ' ||
                case when d.submitted > 0 then 'SUBMITTED'
                     else 'DUE IN ' || (d.due_date - v_today) || ' DAY(S)' end
            );
        end loop;

        if v_count = 0 then
            dbms_output.put_line('No deadlines in the next ' || p_days || ' days.');
        end if;
    end my_deadlines;


procedure my_progress(p_username in varchar2) is
        v_id      number;
        v_today   date := fn_today;
        v_missing number;
        v_verdict varchar2(20);

cursor c_prog(cp_id number, cp_today date) is
select r.code_module || '-' || r.code_presentation as course, count(a.id_assessment) as due_so_far, count(s.submission_id)  as submitted,
    sum(case when s.is_late = 'Y' then 1 else 0 end) as late, round(avg(s.score), 1)  as avg_score
from registration r
join assessments a on a.code_module = r.code_module
 and a.code_presentation = r.code_presentation and a.weight > 0 and a.assessment_type = 'TMA' and a.due_date < cp_today
left join submissions s on s.registration_id = r.registration_id
  and s.id_assessment = a.id_assessment and s.submitted_date <= cp_today
where r.id_student = cp_id
group by r.code_module, r.code_presentation
order by r.code_presentation, r.code_module;

    begin
        start_student(p_username, v_id);

        dbms_output.put_line('Progress for ' || upper(p_username) ||
                             ' (weighted assessments already due, today = ' || to_char(v_today, 'DD-MON-YYYY') || ')');
        dbms_output.put_line(rpad('COURSE', 12) || lpad('DUE', 5) || lpad('DONE', 6) || lpad('LATE', 6) ||
                             lpad('MISSING', 9) || lpad('AVG', 7) || '  VERDICT');
        dbms_output.put_line(rpad('-', 70, '-'));

        for p in c_prog(v_id, v_today) loop
            v_missing := p.due_so_far - p.submitted;

            if v_missing >= 1 or p.late >= 2 or nvl(p.avg_score, 100) < 40 then
                v_verdict := 'FALLING BEHIND';
            else
                v_verdict := 'ON TRACK';
            end if;

            dbms_output.put_line(
                rpad(p.course, 12) ||
                lpad(p.due_so_far, 5) ||
                lpad(p.submitted, 6) ||
                lpad(p.late, 6) ||
                lpad(v_missing, 9) ||
                lpad(nvl(to_char(p.avg_score), '-'), 7) ||
                '  ' || v_verdict
            );
        end loop;
    end my_progress;


    procedure my_reminders(p_username in varchar2) is
        v_id    number;
        v_count number := 0;
    begin
        start_student(p_username, v_id);

        dbms_output.put_line('Pending reminders for ' || upper(p_username));
        dbms_output.put_line(rpad('-', 60, '-'));

        for rm in (select m.remind_date,
                          a.code_module || '-' || a.code_presentation as course,
                          m.id_assessment, a.due_date
                   from reminders m
                   join registration r on r.registration_id = m.registration_id
                   join assessments a on a.id_assessment = m.id_assessment
                   where r.id_student = v_id
                     and m.status = 'PENDING'
                   order by m.remind_date) loop
            v_count := v_count + 1;
            dbms_output.put_line(
                to_char(rm.remind_date, 'DD-MON-YYYY') ||
                rpad('  ' || rm.course, 15) ||
                lpad(rm.id_assessment, 8) ||
                '  due ' || to_char(rm.due_date, 'DD-MON-YYYY')
            );
        end loop;

        if v_count = 0 then
            dbms_output.put_line('No pending reminders.');
        end if;
    end my_reminders;


    procedure request_support(p_username in varchar2, p_module in varchar2,
                              p_presentation in varchar2, p_reason in varchar2) is
        v_id number;
        v_reg registration.registration_id%type;
        v_lect courses.lecturer_id%type;
        v_open number;
        v_case_id support.case_id%type;
    begin
        start_student(p_username, v_id);
        
        if trim(p_reason) is null then
        raise_application_error(-20023, 'Please give a reason for the support request');
        end if;

        select registration_id into v_reg from registration
        where id_student = v_id
          and code_module = upper(trim(p_module))
          and code_presentation = upper(trim(p_presentation));

        select count(*) into v_open from support
        where registration_id = v_reg and status in ('OPEN', 'IN_PROGRESS');

        if v_open > 0 then
            raise_application_error(-20022, 'You already have an open support case for this course');
        end if;

        select lecturer_id into v_lect from courses
        where code_module = upper(trim(p_module))
          and code_presentation = upper(trim(p_presentation));

        insert into support (registration_id, assigned_to, opened_by, reason, status)
        values (v_reg, v_lect, session_pkg.get_user_id(), p_reason, 'OPEN')
        returning case_id into v_case_id;

        commit;
        dbms_output.put_line('Support case ' || v_case_id || ' opened for ' ||
                             upper(p_module) || '-' || upper(p_presentation));
    exception
        when no_data_found then
            raise_application_error(-20021, upper(p_username) || ' is not registered in ' ||
                                    upper(p_module) || '-' || upper(p_presentation) || ' (rule 4)');
    end request_support;

end student_pkg;
/

set serveroutput on
-- an active AAA-2014J student (not STU_6516, which is inactive)
select 'STU_' || id_student from registration
where code_module = 'AAA' and code_presentation = '2014J' and date_unregistration is null and id_student <> 6516 and rownum <= 3;

exec student_pkg.my_deadlines('STU_24734');
exec student_pkg.my_progress('STU_24734');
exec student_pkg.my_reminders('STU_24734');

-- expected to FAIL: inactive (rule 3)
exec student_pkg.my_deadlines('STU_6516'); 

-- expected to FAIL: not a student (-20020)
exec student_pkg.my_deadlines('LEC_AAA'); 

-- not registered there (rule 4), -20021
exec student_pkg.request_support('STU_24734', 'BBB', '2014J', 'help'); 


--admin_pkg
-- admin_pkg: rule 3 management, settings, reminders

create or replace package admin_pkg is
    e_not_admin exception;
    pragma exception_init(e_not_admin, -20040);

    procedure set_user_status   (p_admin in varchar2, p_username in varchar2, p_status in varchar2);
    procedure set_today         (p_admin in varchar2, p_date in date);
    procedure generate_reminders(p_admin in varchar2, p_days_ahead in number default 7,
                                 p_days_before in number default 3);
    procedure send_due_reminders(p_admin in varchar2);
    procedure system_summary    (p_admin in varchar2);
end admin_pkg;
/

create or replace package body admin_pkg is

    -- 1. log in and check role
    procedure start_admin(p_admin in varchar2) is
    begin
        session_pkg.set_user(p_admin);
        if session_pkg.get_role <> 'ADMIN' then
            raise_application_error(-20040, upper(p_admin) || ' is not an admin: only admins can use admin_pkg');
        end if;
    end start_admin;


    -- rule 3: activate / deactivate accounts
    procedure set_user_status(p_admin in varchar2, p_username in varchar2, p_status in varchar2) is
        v_status varchar2(10) := upper(trim(p_status));
    begin
        start_admin(p_admin);

        if v_status is null or v_status not in ('ACTIVE', 'INACTIVE') then
            raise_application_error(-20041, 'Invalid status "' || p_status || '": use ACTIVE or INACTIVE');
        end if;

        if upper(trim(p_username)) = upper(trim(p_admin)) and v_status = 'INACTIVE' then
            raise_application_error(-20042, 'An admin cannot deactivate their own account');
        end if;

        update users set status = v_status where username = upper(trim(p_username));
        if sql%rowcount = 0 then
            raise_application_error(-20001, 'User ' || p_username || ' does not exist');
        end if;

        commit;
        dbms_output.put_line('User ' || upper(p_username) || ' is now ' || v_status);
    end set_user_status;


    -- moves the system "today"
    procedure set_today(p_admin in varchar2, p_date in date) is
    v_old settings.setting_value%type;
    
    begin
        start_admin(p_admin);
        if p_date is null then
            raise_application_error(-20043, 'Please give a date');
        end if;
        
        select setting_value into v_old                             
        from settings 
        where setting_name = 'CURRENT_DATE';
        
        update settings
        set setting_value = to_char(p_date, 'YYYY-MM-DD'),
            updated_by = session_pkg.get_user_id(),
            updated_at = sysdate
        where setting_name = 'CURRENT_DATE';
        
        log_history('SETTINGS', 'CURRENT_DATE', 'UPDATE', v_old, to_char(p_date, 'YYYY-MM-DD'));
        
        commit;
        dbms_output.put_line('System date is now ' || to_char(p_date, 'DD-MON-YYYY'));
    end set_today;


    -- Q3: generate PENDING reminders for upcoming deadlines
    procedure generate_reminders(p_admin in varchar2, p_days_ahead in number default 7,
                                 p_days_before in number default 3) is
        v_today date := fn_today;
        v_count number;
    begin
        start_admin(p_admin);

        insert into reminders (registration_id, id_assessment, remind_date, status)
        select r.registration_id, a.id_assessment,
               greatest(a.due_date - p_days_before, v_today), 'PENDING'
        from assessments a
        join registration r on r.code_module = a.code_module
                           and r.code_presentation = a.code_presentation
        where a.due_date between v_today and v_today + p_days_ahead
          and (r.date_unregistration is null or r.date_unregistration > v_today)
          and not exists (select 1 from submissions s
                          where s.registration_id = r.registration_id
                            and s.id_assessment = a.id_assessment
                            and s.submitted_date <= v_today)
          and not exists (select 1 from reminders m
                          where m.registration_id = r.registration_id
                            and m.id_assessment = a.id_assessment);
        v_count := sql%rowcount;

        commit;
        dbms_output.put_line(v_count || ' reminder(s) created for deadlines between ' ||
                             to_char(v_today, 'DD-MON-YYYY') || ' and ' ||
                             to_char(v_today + p_days_ahead, 'DD-MON-YYYY'));
    end generate_reminders;


    -- Q3: mark due reminders as SENT
    procedure send_due_reminders(p_admin in varchar2) is
        v_today date := fn_today;
        v_count number;
    begin
        start_admin(p_admin);
        update reminders set status = 'SENT'
        where status = 'PENDING' and remind_date <= v_today;
        v_count := sql%rowcount;
        commit;
        dbms_output.put_line(v_count || ' reminder(s) sent (marked SENT) on ' || to_char(v_today, 'DD-MON-YYYY'));
    end send_due_reminders;


    -- quick overview of the system
    procedure system_summary(p_admin in varchar2) is
        v_n number;
    begin
        start_admin(p_admin);
        dbms_output.put_line('==== SYSTEM SUMMARY (today = ' || to_char(fn_today, 'DD-MON-YYYY') || ') ====');

        select count(*) into v_n from users where role_name = 'STUDENT' and status = 'ACTIVE';
        dbms_output.put_line(rpad('  active students', 30) || v_n);

        select count(*) into v_n from users where role_name = 'STUDENT' and status = 'INACTIVE';
        dbms_output.put_line(rpad('  inactive students', 30) || v_n);

        select count(*) into v_n from users where role_name = 'LECTURER';
        dbms_output.put_line(rpad('  lecturers', 30) || v_n);

        select count(*) into v_n from users where role_name = 'ADMIN';
        dbms_output.put_line(rpad('  admins', 30) || v_n);

        select count(*) into v_n from registration where date_unregistration is null or date_unregistration > fn_today;
        dbms_output.put_line(rpad('  active registrations', 30) || v_n);

        select count(*) into v_n from reminders where status = 'PENDING';
        dbms_output.put_line(rpad('  pending reminders', 30) || v_n);

        select count(*) into v_n from reminders where status = 'SENT';
        dbms_output.put_line(rpad('  sent reminders', 30) || v_n);

        select count(*) into v_n from support where status = 'OPEN';
        dbms_output.put_line(rpad('  open support cases', 30) || v_n);

        select count(*) into v_n from support where status = 'IN_PROGRESS';
        dbms_output.put_line(rpad('  in-progress cases', 30) || v_n);

        select count(*) into v_n from history;
        dbms_output.put_line(rpad('  history rows', 30) || v_n);
    end system_summary;

end admin_pkg;
/

--testing 
set serveroutput on

exec admin_pkg.generate_reminders('ADMIN1');

exec student_pkg.my_reminders('STU_24734');

exec admin_pkg.system_summary('ADMIN1');

-- expected to FAIL: not an admin, -20040
exec admin_pkg.generate_reminders('LEC_AAA');

-- expected to FAIL: invalid status, -20041
exec admin_pkg.set_user_status('ADMIN1', 'LEC_GGG', 'MAYBE');

-- expected to FAIL: cannot deactivate yourself, -20042
exec admin_pkg.set_user_status('ADMIN1', 'ADMIN1', 'INACTIVE');


-- lecturer_pkg: Q1, Q4, Q5 and rules 5, 11, 12

create or replace package lecturer_pkg is
    e_not_lecturer exception;
    pragma exception_init(e_not_lecturer, -20030);
    e_not_your_course exception;
    pragma exception_init(e_not_your_course, -20031);

    procedure my_courses (p_username in varchar2);
    procedure upcoming_deadlines (p_username in varchar2, p_days in number default 7);
    procedure students_falling_behind (p_username in varchar2, p_module in varchar2, p_presentation in varchar2);
    procedure frequent_late (p_username in varchar2, p_module in varchar2, p_presentation in varchar2, p_min_late in number default 3);
    procedure at_risk_students (p_username in varchar2, p_module in varchar2, p_presentation in varchar2, p_level in varchar2 default 'HIGH');
    procedure change_deadline (p_username in varchar2, p_id_assessment in number, p_new_date in date);
    procedure my_cases (p_username in varchar2);
    procedure update_case (p_username in varchar2, p_case_id in number,  p_status in varchar2);
end lecturer_pkg;
/

create or replace package body lecturer_pkg is

    --login and check role
    procedure start_lecturer(p_username in varchar2) is
    begin
        session_pkg.set_user(p_username);
        --rule 3
        if session_pkg.get_role <> 'LECTURER' then
            raise_application_error(-20030, upper(p_username) || ' is not a lecturer: only lecturers can use lecturer_pkg');
        end if;
    end start_lecturer;

    -- the curent user must be the lecturer of this course (rule 5 and 11)
    procedure check_course(p_module in varchar2, p_presentation in varchar2) is
        v_lect courses.lecturer_id%type;
    begin
        select lecturer_id into v_lect from courses
        where code_module = upper(trim(p_module)) and code_presentation = upper(trim(p_presentation));
        
        if v_lect is null or v_lect <> session_pkg.get_user_id() then
            raise_application_error(-20031, 'You are not the lecturer for ' || upper(p_module) || '-' || upper(p_presentation) || '(rule5)');
        end if;
    exception
        when no_data_found then
            raise_application_error(-20031, 'Course ' || upper(p_module) || '-' ||
                                    upper(p_presentation) || ' does not exist');
    end check_course;


    procedure my_courses(p_username in varchar2) is
    begin
        start_lecturer(p_username);
        dbms_output.put_line('Courses taught by ' || upper(p_username));
        dbms_output.put_line(rpad('-', 60, '-'));
        
        for c in (select code_module, code_presentation, start_date,
                         (select count(*) from registration r 
                          where r.code_module = courses.code_module 
                            and r.code_presentation = courses.code_presentation
                            and (r.date_unregistration is null or r.date_unregistration > fn_today)) as active_regs
                  from courses 
                  where lecturer_id = session_pkg.get_user_id()
                  order by code_module, code_presentation) 
        loop
            dbms_output.put_line(rpad(c.code_module || '-' || c.code_presentation, 12) ||
                                 rpad(to_char(c.start_date, 'DD-MON-YYYY'), 15) ||
                                 lpad(c.active_regs, 8) || ' active students');
        end loop;
    end my_courses;

    --q1 for lecturers
    procedure upcoming_deadlines(p_username in varchar2, p_days in number default 7) is
        v_today date := fn_today;
        v_count number := 0;
    begin
        start_lecturer(p_username);
        dbms_output.put_line('Upcoming deadlines in your courses, next ' || p_days || ' days (today = ' || to_char(v_today, 'DD-MON-YYYY') || ')');
        dbms_output.put_line(rpad('-', 80, '-'));
        
        for a in (select a.code_module || '-' || a.code_presentation as course,
            a.id_assessment, a.assessment_type, a.weight, a.due_date,
                (select count(*) from submissions s  where s.id_assessment = a.id_assessment 
                 and s.submitted_date <= v_today) as submitted,
                (select count(*) from registration r where r.code_module = a.code_module 
                and r.code_presentation = a.code_presentation
                            and (r.date_unregistration is null or r.date_unregistration > v_today)) as active_students
                  from assessments a
                  join courses c on c.code_module = a.code_module and c.code_presentation = a.code_presentation
                  where c.lecturer_id = session_pkg.get_user_id()
                    and a.due_date between v_today and v_today + p_days
                  order by a.due_date) 
        loop
        v_count := v_count + 1;
            dbms_output.put_line(rpad(a.course, 12) || lpad(a.id_assessment, 8) || rpad('  ' || a.assessment_type, 8) ||
             lpad(a.weight, 5) || '  ' || to_char(a.due_date, 'DD-MON-YYYY') || lpad(a.submitted || '/' || a.active_students, 12) || ' submitted');
        end loop;
        
        if v_count = 0 then
        dbms_output.put_line('No deadlines in your courses in te next ' || p_days || ' days.');
        end if;
        
    end upcoming_deadlines;

    --q4 about same counting and thresholds as student_pkg.my_progress
    procedure students_falling_behind(p_username in varchar2, p_module in varchar2,  p_presentation in varchar2) is
        v_today date := fn_today;
        v_missing number;
        v_verdict varchar2(20);
        v_count number := 0;
        
    begin
        start_lecturer(p_username);
        check_course(p_module, p_presentation);
        
        --rule 5
        dbms_output.put_line('Students falling behind in ' || upper(p_module) || '-' ||  upper(p_presentation) || ' (today = ' || to_char(v_today, 'DD-MON-YYYY') || ')');
        dbms_output.put_line(rpad('-', 70, '-'));
        dbms_output.put_line(rpad('STUDENT', 12) || lpad('DUE', 8) || lpad('DONE', 8) || lpad('LATE', 8) || lpad('MISSING', 10) || lpad('AVG', 8));
        
        for p in (select r.id_student,  count(a.id_assessment) as due_so_far, count(s.submission_id) as submitted,
         sum(case when s.is_late = 'Y' then 1 else 0 end) as late, round(avg(s.score), 1) as avg_score
                  from registration r
                  join assessments a on a.code_module = r.code_module and a.code_presentation = r.code_presentation
                  and a.weight > 0  and a.assessment_type = 'TMA' and a.due_date < v_today
        --rule 10
                  left join submissions s on s.registration_id = r.registration_id
                 and s.id_assessment = a.id_assessment and s.submitted_date <= v_today
                  where r.code_module = upper(trim(p_module)) and r.code_presentation = upper(trim(p_presentation))
                    and (r.date_unregistration is null or r.date_unregistration > v_today)
                  group by r.id_student
                  order by r.id_student)
                  
                  loop
            
            v_missing := p.due_so_far - p.submitted;
            
            if v_missing >= 1 or p.late >= 2 or nvl(p.avg_score, 100) < 40 then
                v_verdict := 'FALLING BEHIND';
            else
                v_verdict := 'ON TRACK';
            end if;

            if v_verdict = 'FALLING BEHIND' then
                v_count :=v_count + 1;
                dbms_output.put_line(rpad('STU_' || p.id_student, 12) || lpad(p.due_so_far, 8) || lpad(p.submitted, 8) ||  lpad(p.late, 8) || lpad(v_missing, 10) || lpad(nvl(to_char(p.avg_score), '-'), 8));
            end if;
        end loop;
        
        if v_count = 0 then
        dbms_output.put_line('No students falling behind.');
        else 
            dbms_output.put_line(v_count || ' student(s) falling behing');
        end if;
        
    end students_falling_behind;

    --q5 for students who submit late often
    procedure frequent_late(p_username in varchar2, p_module in varchar2,
     p_presentation in varchar2, p_min_late in number default 3) is
        v_today date := fn_today;
        v_count number := 0;
        
    begin
        start_lecturer(p_username);
        check_course(p_module, p_presentation);

    --rule 5
        dbms_output.put_line('Students with ' || p_min_late || '+ late weighted submissions in ' || upper(p_module) || '-' || upper(p_presentation) || '(today = ' || to_char(v_today, 'DD-MON-YYYY') || ')');
        dbms_output.put_line(rpad('-', 70, '-'));
        dbms_output.put_line(rpad('STUDENT', 12) || lpad('LATE', 8) || lpad('AVG DAYS', 12) || lpad('OPEN CASE', 12));
        
        for l in (select r.id_student, r.registration_id, count(*) as late_count, round(avg(s.days_late), 1) as avg_days_late, 
                (select case when count(*) > 0 then 'Y' else 'N' end
                from support p
                where p.registration_id = r.registration_id and p.status in ('OPEN', 'IN_PROGRESS')) as has_case
                  from registration r
                  join submissions s on s.registration_id = r.registration_id and s.submitted_date <= v_today
                  join assessments a on a.id_assessment = s.id_assessment and a.weight > 0 and a.assessment_type = 'TMA'
                  where r.code_module = upper(trim(p_module)) and r.code_presentation = upper(trim(p_presentation))
                    and (r.date_unregistration is null or r.date_unregistration > v_today)
                    and s.is_late = 'Y'
                  group by r.id_student, r.registration_id
                  having count(*) >= p_min_late
                  order by count(*) desc, r.id_student) 
        loop
        v_count := v_count + 1;
            dbms_output.put_line(rpad('STU_' || l.id_student, 12) || lpad(l.late_count, 8) ||  lpad(l.avg_days_late, 12) || lpad(l.has_case, 12));
        end loop;
        
        if v_count = 0 then
            dbms_output.put_line('No students with ' || p_min_late || 'or more late submissions.');
        else
            dbms_output.put_line(v_count || ' student(s) found ');
        end if;
        
    end frequent_late;

    -- prediction used in the system, warn the lecturer about students whose next TMA is likely to be late
    procedure at_risk_students(p_username in varchar2, p_module in varchar2,
                               p_presentation in varchar2, p_level in varchar2 default 'HIGH') is
        v_level  varchar2(10) := upper(trim(p_level));
        v_course varchar2(30) := upper(trim(p_module)) || '-' || upper(trim(p_presentation));
        v_count  number := 0;
    begin
        start_lecturer(p_username);
        check_course(p_module, p_presentation);                -- rule 5

        if v_level is null or v_level not in ('HIGH', 'MEDIUM', 'LOW') then
            raise_application_error(-20036, 'Invalid risk level "' || p_level || '": use HIGH, MEDIUM or LOW');
        end if;

        dbms_output.put_line('WARNING: ' || v_level || '-risk students in ' || v_course ||
                             ' (predicted chance that the next TMA is late)');
        dbms_output.put_line(rpad('-', 70, '-'));
        dbms_output.put_line(rpad('STUDENT', 14) || lpad('RISK', 8) || lpad('OPEN CASE', 12) || '   PREDICTED ON');

        for r in (select v.username,
                         round(100 * v.predicted_value, 1) as risk_pct,
                         v.predicted_at,
                         (select case when count(*) > 0 then 'Y' else 'N' end
                          from support p
                          where p.registration_id = v.registration_id
                            and p.status in ('OPEN', 'IN_PROGRESS')) as has_case
                  from v_risk_predictions v
                  where v.course = v_course
                    and v.risk_level = v_level
                  order by v.predicted_value desc) loop
            v_count := v_count + 1;
            dbms_output.put_line(rpad(r.username, 14) || lpad(r.risk_pct || '%', 8) ||
                                 lpad(r.has_case, 12) || '   ' || to_char(r.predicted_at, 'DD-MON-YYYY'));
        end loop;

        if v_count = 0 then
            dbms_output.put_line('No ' || v_level || '-risk students in this course.');
        else
            dbms_output.put_line(v_count || ' student(s) at ' || v_level ||
                                 ' risk: consider a reminder or a support case before the next deadline.');
        end if;
    end at_risk_students;

    --rule 11 and 12, trigger checks authorisation and moves reminders, the procedure firts give clear messages
    procedure change_deadline(p_username in varchar2, p_id_assessment in number, p_new_date in date) is
        v_old assessments.due_date%type;
        v_module assessments.code_module%type;
        v_pres assessments.code_presentation%type;
    begin
        start_lecturer(p_username);
        
        if p_new_date is null then
            raise_application_error(-20035, 'Please give the new deadline date');
        end if;

        select due_date, code_module, code_presentation into v_old, v_module, v_pres
        from assessments 
        where id_assessment = p_id_assessment;

        check_course(v_module, v_pres);
        
        --rule 11
        -- trg_deadline_authorises, trg_deadline_reminders and trg_hist_assessments fire 
        update assessments set due_date = p_new_date 
        where id_assessment = p_id_assessment;

        commit;
        dbms_output.put_line('Deadline for assessment ' || p_id_assessment || ' changed from ' || to_char(v_old, 'DD-MON-YYYY') || ' to ' || to_char(p_new_date, 'DD-MON-YYYY'));
    exception
        when no_data_found then
            raise_application_error(-20034, 'Assessment ' || p_id_assessment || ' does not exist');
    end change_deadline;


    procedure my_cases(p_username in varchar2) is
    v_count number :=0;
    
    begin
        start_lecturer(p_username);
        dbms_output.put_line('Support cases assigned to ' || upper(p_username));
        dbms_output.put_line(rpad('-', 90, '-'));
        
        for c in (select s.case_id, r.id_student, r.code_module || '-' || r.code_presentation as course, s.status, s.opened_at, s.reason
                  from support s
                  join registration r on r.registration_id = s.registration_id
                  where s.assigned_to = session_pkg.get_user_id()
                  order by s.status, s.opened_at) 
        loop
        v_count := v_count + 1;
            dbms_output.put_line(rpad('Case ' || c.case_id, 10) || rpad('STU_' || c.id_student, 12) || rpad(c.course, 12) || rpad(c.status, 13) || to_char(c.opened_at, 'DD-MON-YYYY') || '  ' || substr(c.reason, 1, 40));
        end loop;
        
        if v_count = 0 then
            dbms_output.put_line('No support cases assigned to you.');
        end if;
        
    end my_cases;

    --rule 5, only assigned lecturer can update a case
    procedure update_case(p_username in varchar2, p_case_id in number, p_status in varchar2) is
        v_assigned support.assigned_to%type;
        v_status varchar2(15) := upper(trim(p_status));
    begin
        start_lecturer(p_username);

        if v_status is null or v_status not in ('OPEN', 'IN_PROGRESS', 'CLOSED') then
            raise_application_error(-20033, 'Invalid status "' || p_status || '": use OPEN, IN_PROGRESS or CLOSED');
        end if;

        select assigned_to into v_assigned 
        from support 
        where case_id = p_case_id;

        if v_assigned is null or v_assigned <> session_pkg.get_user_id() then
            raise_application_error(-20031, 'Case ' || p_case_id || ' is not assigned to you (rule 5)');
        end if;

        -- closed_at is record keeping timestamp
        update support set status = v_status,
               closed_at = case when v_status = 'CLOSED' then sysdate else null end
        where case_id = p_case_id;

        commit;
        dbms_output.put_line('Case ' || p_case_id || ' is now ' || v_status);
    
    exception
        when no_data_found then
            raise_application_error(-20032, 'Support case ' || p_case_id || ' does not exist');
    end update_case;

end lecturer_pkg;
/

set serveroutput on

exec lecturer_pkg.my_courses('LEC_AAA');

exec lecturer_pkg.upcoming_deadlines('LEC_AAA');

exec lecturer_pkg.students_falling_behind('LEC_AAA', 'AAA', '2014J');

exec lecturer_pkg.frequent_late('LEC_AAA', 'AAA', '2014J', 1);

-- expected to FAIL: not your course (rule 5), -20031
exec lecturer_pkg.frequent_late('LEC_BBB', 'AAA', '2014J');

exec lecturer_pkg.my_cases('LEC_AAA');

-- expected to FAIL: not a lecturer, -20030
exec lecturer_pkg.my_courses('STU_24734');

-- expected to FAIL: inactive (rule 3), -20002
exec lecturer_pkg.my_courses('LEC_GGG');

exec lecturer_pkg.at_risk_students('LEC_CCC', 'CCC', '2014J');

exec lecturer_pkg.at_risk_students('LEC_AAA', 'AAA', '2014J', 'MEDIUM');

-- expected to FAIL: not your course (rule 5), -20031
exec lecturer_pkg.at_risk_students('LEC_BBB', 'AAA', '2014J');

-- expected to FAIL: invalid risk level, -20036
exec lecturer_pkg.at_risk_students('LEC_AAA', 'AAA', '2014J', 'EXTREME');