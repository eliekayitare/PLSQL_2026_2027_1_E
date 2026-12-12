-- demo_video.sql - DeadlineRescue database demo
-- Run ONE section at a time: select it, press F5 (Run Script) or ctrl + enter.
-- Clear Script Output (eraser icon) before each section.
-- Everything here is read-only, fails on purpose, or ends with ROLLBACK:
-- the data is the same after the demo.

set serveroutput on



-- 1. DATABASE DESIGN: 13 tables, each with keys and checks

select table_name,
       count(case when constraint_type = 'P' then 1 end) pk,
       count(case when constraint_type = 'R' then 1 end) fk,
       count(case when constraint_type = 'U' then 1 end) uq,
       count(case when constraint_type = 'C' and constraint_name not like 'SYS%' then 1 end) chk_nn
from user_constraints
where table_name not like 'STAG%' and table_name not like 'BIN$%'
group by table_name
order by table_name;



-- 2. DATA LOADED AND CLEANED: every row accounted for

select 'courses' tbl, count(*) n from courses
union all select 'students',     count(*) from students
union all select 'registration', count(*) from registration
union all select 'assessments',  count(*) from assessments
union all select 'submissions',  count(*) from submissions
union all select 'stag_studentassessment (raw)', count(*) from stag_studentassessment;

select source_table, reason, count(*) n
from rejected_rows
group by source_table, reason
order by n desc;


-- 3. BREAK BUSINESS RULES ON PURPOSE (own ORA-20xxx messages)
-- rule 4: student asks for support in a course he is not registered in
exec student_pkg.request_support('STU_24734', 'BBB', '2014J', 'help');

-- rule 5: lecturer reads another lecturer's course
exec lecturer_pkg.students_falling_behind('LEC_AAA', 'BBB', '2014J');

-- same call on her own course works
exec lecturer_pkg.students_falling_behind('LEC_AAA', 'AAA', '2014J');

-- rule 2: score above 100 is refused by the CHECK constraint
insert into submissions (registration_id, id_assessment, submitted_day, submitted_date, score, is_banked)
select r.registration_id, a.id_assessment, 0, date '2014-11-18', 150, 'N'
from registration r
join assessments a on a.code_module = r.code_module and a.code_presentation = r.code_presentation
where not exists (select 1 from submissions s
                  where s.registration_id = r.registration_id and s.id_assessment = a.id_assessment)
  and rownum = 1;
rollback;



-- 4. ROLES AND INACTIVE ACCOUNTS ARE STOPPED

-- rule 3: inactive student
exec student_pkg.my_deadlines('STU_6516');

-- rule 3: inactive lecturer
exec lecturer_pkg.my_courses('LEC_GGG');

-- wrong role: a lecturer on the student screen
exec student_pkg.my_deadlines('LEC_AAA');

-- wrong role: a lecturer tries an admin action
exec admin_pkg.set_today('LEC_AAA', date '2014-12-01');



-- 5. TRIGGERS FIRING (4 automatic actions)

select trigger_name, trigger_type, triggering_event, table_name, status
from user_triggers
order by table_name, trigger_name;

-- 5a. trg_submissions_late: sets the late flag and days late itself (rules 7-8)
declare
    v_ass  assessments.id_assessment%type;
    v_due  assessments.due_date%type;
    v_reg  registration.registration_id%type;
    v_late submissions.is_late%type;
    v_days submissions.days_late%type;
begin
    select a.id_assessment, a.due_date, r.registration_id into v_ass, v_due, v_reg
    from assessments a
    join registration r on r.code_module = a.code_module and r.code_presentation = a.code_presentation
    where a.code_presentation = '2014J'
      and not exists (select 1 from submissions s
                      where s.registration_id = r.registration_id and s.id_assessment = a.id_assessment)
      and rownum = 1;

    -- submitted 3 days late, but we pass "not late / 0 days" on purpose
    insert into submissions (registration_id, id_assessment, submitted_day, submitted_date, score, is_banked, is_late, days_late)
    values (v_reg, v_ass, 0, v_due + 3, 70, 'N', 'N', 0);

    select is_late, days_late into v_late, v_days
    from submissions where registration_id = v_reg and id_assessment = v_ass;
    dbms_output.put_line('passed in: N / 0   stored by trigger: ' || v_late || ' / ' || v_days);
    rollback;
end;
/

-- 5b. trg_deadline_reminders: reminders follow a deadline change (rule 12)
declare
    v_ass  assessments.id_assessment%type;
    v_due  assessments.due_date%type;
    v_reg  registration.registration_id%type;
begin
    select a.id_assessment, a.due_date, r.registration_id into v_ass, v_due, v_reg
    from assessments a
    join registration r on r.code_module = a.code_module and r.code_presentation = a.code_presentation
    where a.code_module = 'AAA' and a.code_presentation = '2014J' and rownum = 1;

    insert into reminders (registration_id, id_assessment, remind_date, status)
    values (v_reg, v_ass, v_due - 3, 'PENDING');

    session_pkg.set_user('LEC_AAA');
    update assessments set due_date = due_date + 5 where id_assessment = v_ass;

    for r in (select status, remind_date from reminders
              where registration_id = v_reg and id_assessment = v_ass) loop
        dbms_output.put_line(r.status || ' reminder now on ' || to_char(r.remind_date, 'DD-MON-YYYY') ||
                             ' (was ' || to_char(v_due - 3, 'DD-MON-YYYY') || ')');
    end loop;
    session_pkg.clear_user;
    rollback;
end;
/

-- 5c. trg_auto_support: the 3rd late TMA opens a support case automatically
declare
    v_reg registration.registration_id%type;
    v_ass assessments.id_assessment%type;
    v_due assessments.due_date%type;
begin
    select r.registration_id into v_reg
    from registration r
    where r.code_presentation = '2014J'
      and (select count(*) from submissions s join assessments a on a.id_assessment = s.id_assessment
           where s.registration_id = r.registration_id and s.is_late = 'Y'
             and a.assessment_type = 'TMA' and a.weight > 0) = 2
      and not exists (select 1 from support p where p.registration_id = r.registration_id
                      and p.status in ('OPEN', 'IN_PROGRESS'))
      and exists (select 1 from assessments a where a.code_module = r.code_module
                  and a.code_presentation = r.code_presentation
                  and a.assessment_type = 'TMA' and a.weight > 0
                  and not exists (select 1 from submissions s where s.registration_id = r.registration_id
                                  and s.id_assessment = a.id_assessment))
      and rownum = 1;

    select a.id_assessment, a.due_date into v_ass, v_due
    from assessments a join registration r on r.code_module = a.code_module
                                          and r.code_presentation = a.code_presentation
    where r.registration_id = v_reg and a.assessment_type = 'TMA' and a.weight > 0
      and not exists (select 1 from submissions s where s.registration_id = v_reg and s.id_assessment = a.id_assessment)
      and rownum = 1;

    insert into submissions (registration_id, id_assessment, submitted_day, submitted_date, score, is_banked, is_late, days_late)
    values (v_reg, v_ass, 0, v_due + 2, 60, 'N', 'N', 0);

    for c in (select p.case_id, u.username, p.status, p.reason
              from support p left join users u on u.user_id = p.assigned_to
              where p.registration_id = v_reg) loop
        dbms_output.put_line('case ' || c.case_id || ' | ' || c.username || ' | ' || c.status || ' | ' || c.reason);
    end loop;
    rollback;
end;
/

-- 5d. trg_deadline_authorised: deadline changed directly in SQL (rule 11)
exec session_pkg.clear_user;
update assessments set due_date = due_date + 1
where code_module = 'AAA' and code_presentation = '2014J' and rownum = 1;

exec session_pkg.set_user('STU_24734');
update assessments set due_date = due_date + 1
where code_module = 'AAA' and code_presentation = '2014J' and rownum = 1;

exec session_pkg.set_user('LEC_BBB');
update assessments set due_date = due_date + 1
where code_module = 'AAA' and code_presentation = '2014J' and rownum = 1;

exec session_pkg.clear_user;
rollback;


-- 6. HISTORY: who changed what, and when
begin
    session_pkg.set_user('LEC_AAA');
    update assessments set due_date = due_date + 2
    where code_module = 'AAA' and code_presentation = '2014J' and rownum = 1;

    session_pkg.set_user('ADMIN1');
    update users set status = 'ACTIVE' where username = 'LEC_GGG';

    for h in (select h.table_name, h.record_key, h.old_value, h.new_value,
                     u.username, to_char(h.changed_at, 'DD-MON HH24:MI') at_time
              from history h left join users u on u.user_id = h.changed_by
              order by h.history_id) loop
        dbms_output.put_line(rpad(h.table_name, 13) || rpad(h.record_key, 22) ||
                             rpad(h.old_value || ' -> ' || h.new_value, 50) ||
                             rpad(nvl(h.username, 'SYSTEM'), 10) || h.at_time);
    end loop;
    session_pkg.clear_user;
    rollback;
end;
/



-- 7. PREDICTION USED BY THE SYSTEM

select risk_level, count(*) n from predictions group by risk_level order by 1;

exec lecturer_pkg.at_risk_students('LEC_AAA', 'AAA', '2014J');

-- CHECK AFTER THE DEMO (should match: 3457 PENDING, both INACTIVE, 18-Nov-2014)

select status, count(*) from reminders group by status;
select username, status from users where username in ('LEC_GGG', 'STU_6516');
select setting_value from settings where setting_name = 'CURRENT_DATE';