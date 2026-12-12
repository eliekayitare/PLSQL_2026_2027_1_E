-- 05_triggers.sql
-- session_pkg (current user), triggers, and history triggers

create or replace package session_pkg is
-- custom exceptions, usable by any package or trigger
e_user_not_found exception;
pragma exception_init(e_user_not_found, -20001);
e_user_inactive  exception;
pragma exception_init(e_user_inactive, -20002);

procedure set_user(p_username in varchar2);
function  get_user_id return number;
function  get_role    return varchar2;
procedure clear_user;
end session_pkg;
/

create or replace package body session_pkg is
    g_user_id number;          
    g_role varchar2(20);

procedure set_user(p_username in varchar2) is
    v_id users.user_id%type;
    v_role users.role_name%type;
    v_status users.status%type;
    
begin
-- select the user details
select user_id, role_name, status  into v_id, v_role, v_status
from users 
where username = upper(trim(p_username));

-- check if they are inactive
if v_status = 'INACTIVE' then
 clear_user;
raise_application_error(-20002, 'Account ' || p_username || ' is inactive and cannot perform any action (rule 3)');
end if;

-- store the user details in the session variables
g_user_id := v_id;
g_role := v_role;
        
exception
when no_data_found then
clear_user;
raise_application_error(-20001, 'User ' || p_username || ' does not exist');
end set_user;

function get_user_id return number is
begin
    return g_user_id;
 end;

-- get_role (same pattern as get_user_id)
function get_role return varchar2 is
begin
return g_role;
end;

procedure clear_user is
begin
g_user_id := null;
g_role    := null;
end;

end session_pkg;
/

set serveroutput on
exec session_pkg.set_user('LEC_AAA');

exec dbms_output.put_line(session_pkg.get_user_id || ' ' || session_pkg.get_role);

exec session_pkg.set_user('LEC_GGG');

exec session_pkg.set_user('NOBODY');

-- trg_submissions_late
create or replace trigger trg_submissions_late
before insert or update of submitted_date, id_assessment, is_banked on submissions
for each row
declare
    v_due_date assessments.due_date%type;
begin
-- get the due date for this assessment
select due_date into v_due_date 
from assessments 
where id_assessment = :new.id_assessment;

-- if the submission is banked, it is never late
if :new.is_banked = 'Y' then
    :new.is_late := 'N';
    :new.days_late := 0;
-- if submitted after the due date, it is late
elsif :new.submitted_date > v_due_date then
    :new.is_late := 'Y';
    :new.days_late := :new.submitted_date - v_due_date;
-- otherwise it is on time
else
    :new.is_late := 'N';
    :new.days_late := 0;
end if;

exception 
when no_data_found then
raise_application_error(-20010, 'Assessment ' || :new.id_assessment || ' does not exist');
end;
/

--testing it with a test submission
set serveroutput on
declare
    v_ass assessments.id_assessment%type;
    v_due assessments.due_date%type;
    v_reg registration.registration_id%type;
    v_late submissions.is_late%type;
    v_days submissions.days_late%type;
begin

-- find an assessment and a registration in the same course with no submission yet
select a.id_assessment, a.due_date, r.registration_id
into v_ass, v_due, v_reg
from assessments a
join registration r on r.code_module = a.code_module and r.code_presentation = a.code_presentation
where a.code_presentation = '2014J'
 and not exists (select 1 from submissions s
                  where s.registration_id = r.registration_id and s.id_assessment = a.id_assessment)
 and rownum = 1;

-- insert one 3 days late, willingly passing wrong values for N/0
insert into submissions (registration_id, id_assessment, submitted_day, submitted_date, score, is_banked, is_late, days_late)
values (v_reg, v_ass, 0, v_due + 3, 70, 'N', 'N', 0);

select is_late, days_late into v_late, v_days
from submissions
where registration_id = v_reg and id_assessment = v_ass;

dbms_output.put_line('registration ' || v_reg || ', assessment ' || v_ass || ', due ' || to_char(v_due, 'DD-MON-YYYY'));
dbms_output.put_line('passed in: N / 0   stored by trigger: ' || v_late || ' / ' || v_days);

--remove the test row we used
rollback;

end;
/

--trg_deadline_reminders

create or replace trigger trg_deadline_reminders
after update of due_date on assessments
for each row
when (old.due_date <> new.due_date)

declare
v_shift number;

begin
-- calculate the difference between the new and old due date
v_shift := :new.due_date - :old.due_date;

-- update reminders, shifting remind_date by v_shift,
-- only for this assessment and only for pending ones
update reminders
set remind_date = remind_date + v_shift
where id_assessment = :new.id_assessment and status = 'PENDING';

dbms_output.put_line(sql%rowcount || ' pending reminder(s) moved by ' || v_shift || ' day(s)');
end;
/


set serveroutput on
declare
    v_ass  assessments.id_assessment%type;
    v_due  assessments.due_date%type;
    v_reg  registration.registration_id%type;
    v_rem  reminders.remind_date%type;

begin

-- pick a 2014J assessment and a registration in its course
select a.id_assessment, a.due_date, r.registration_id
into v_ass, v_due, v_reg
from assessments a
join registration r on r.code_module = a.code_module and r.code_presentation = a.code_presentation
where a.code_module = 'AAA' and a.code_presentation = '2014J' and rownum = 1;

-- one PENDING reminder 3 days before, one already SENT
insert into reminders (registration_id, id_assessment, remind_date, status)
values (v_reg, v_ass, v_due - 3, 'PENDING');

insert into reminders (registration_id, id_assessment, remind_date, status)
values (v_reg, v_ass, v_due - 7, 'SENT');

session_pkg.set_user('LEC_AAA');

-- move the deadline 5 days later -> trigger should fire
update assessments set due_date = due_date + 5 
where id_assessment = v_ass;

-- check: PENDING moved to due-3+5 = due+2, SENT unchanged at due-7
for r in (select status, remind_date from reminders
        where registration_id = v_reg and id_assessment = v_ass
        order by status) 
loop
dbms_output.put_line(rpad(r.status, 10) || to_char(r.remind_date, 'DD-MON-YYYY') || '  (old due ' || to_char(v_due, 'DD-MON-YYYY') || ')');
end loop;

session_pkg.clear_user;

rollback;
end;
/

--trg_auto_support
create or replace trigger trg_auto_support
for insert or update of is_late, submitted_date, id_assessment, is_banked on submissions
compound trigger

type t_ids is table of number index by pls_integer;
g_regs t_ids;                   

after each row is
begin
if :new.is_late = 'Y' then
 g_regs(g_regs.count + 1) := :new.registration_id;
end if;
    
end after each row;

after statement is
    v_late number;
    v_open number;
    v_lect courses.lecturer_id%type;
    v_course varchar2(30);
    
begin
for i in 1 .. g_regs.count loop
-- 1. count late, weighted (weight > 0) submissions for g_regs(i)

select count(*) into v_late
from submissions s
join assessments a on a.id_assessment = s.id_assessment
where s.registration_id = g_regs(i) and s.is_late = 'Y' and a.weight > 0 and a.assessment_type = 'TMA';

if v_late >= 3 then
-- 2. count OPEN / IN_PROGRESS cases for g_regs(i)
    select count(*) into v_open
    from support
    where registration_id = g_regs(i) and status in ('OPEN', 'IN_PROGRESS');

    if v_open = 0 then
-- 3. get the lecturer_id and course label
    select c.lecturer_id, c.code_module || '-' || c.code_presentation into v_lect, v_course
    from registration r
    join courses c on c.code_module = r.code_module  and c.code_presentation = r.code_presentation
    where r.registration_id = g_regs(i);

-- 4. insert the support case
    insert into support ( registration_id,  assigned_to, opened_by, reason,  status) 
    values ( g_regs(i),  v_lect,  null, 'System auto-opened: student has ' || v_late || ' late submissions in ' || v_course, 'OPEN');
    end if;
end if;
end loop;

g_regs.delete;
end after statement;

end trg_auto_support;
/

--testing
set serveroutput on
declare
    v_reg  registration.registration_id%type;
    v_ass  assessments.id_assessment%type;
    v_due  assessments.due_date%type;
begin
-- a 2014J registration with exactly 2 late weighted submissions and no open case
select r.registration_id into v_reg
from registration r
where r.code_presentation = '2014J' and (select count(*) from submissions s
    join assessments a on a.id_assessment = s.id_assessment
    where s.registration_id = r.registration_id and s.is_late = 'Y' and a.weight > 0 and a.assessment_type = 'TMA') = 2
      and not exists (select 1 from support p
         where p.registration_id = r.registration_id and p.status in ('OPEN', 'IN_PROGRESS'))
      and exists (select 1 from assessments a where a.code_module = r.code_module
            and a.code_presentation = r.code_presentation and a.weight > 0 and a.assessment_type = 'TMA'
                and not exists (select 1 from submissions s where s.registration_id = r.registration_id
                     and s.id_assessment = a.id_assessment))  and rownum = 1;

-- a weighted assessment in that course they haven't submitted yet
select a.id_assessment, a.due_date into v_ass, v_due
from assessments a
join registration r on r.code_module = a.code_module and r.code_presentation = a.code_presentation
                       
where r.registration_id = v_reg and a.weight > 0 and a.assessment_type = 'TMA' 
and not exists (select 1 from submissions s
where s.registration_id = v_reg and s.id_assessment = a.id_assessment) and rownum = 1;

-- the 3rd late submission -> the trigger should open a case
insert into submissions (registration_id, id_assessment, submitted_day, submitted_date,
 score, is_banked, is_late, days_late)
values (v_reg, v_ass, 0, v_due + 2, 60, 'N', 'N', 0);

for c in (select p.case_id, u.username, p.reason, p.status
from support p 
left join users u on u.user_id = p.assigned_to
where p.registration_id = v_reg) 

loop
dbms_output.put_line('case ' || c.case_id || ' | ' || c.username || ' | ' || c.status || ' | ' || c.reason);
 end loop;

rollback;
end;
/

-- trg_deadline_authorised

create or replace trigger trg_deadline_authorised
before update of due_date on assessments
for each row
when (old.due_date <> new.due_date)
declare
    v_lect   courses.lecturer_id%type;
    v_user   users.username%type;
begin
-- 1. must be logged in
if session_pkg.get_user_id is null then
raise_application_error(-20011, 'You must be logged in to change a deadline (rule 11).');
end if;

-- 2. must be a lecturer
if session_pkg.get_role <> 'LECTURER' then
raise_application_error(-20012, 'Only lecturers can change assessment deadlines (rule 11).');
 end if;

-- 3. get the lecturer assigned to this course
select lecturer_id into v_lect 
from courses
where code_module = :new.code_module  and code_presentation = :new.code_presentation;

-- 4. must be the lecturer of this specific course
if v_lect is null or v_lect <> session_pkg.get_user_id then
select username into v_user 
from users 
where user_id = session_pkg.get_user_id;
raise_application_error(-20013, v_user || ' is not the lecturer for ' || :new.code_module || '-' || :new.code_presentation || ' (rule 11)');
end if;

end;
/

--testing
set serveroutput on
declare
v_ass assessments.id_assessment%type;

procedure try_change(p_label varchar2) is
begin
 update assessments set due_date = due_date + 1 where id_assessment = v_ass;
 dbms_output.put_line(rpad(p_label, 30) || 'ALLOWED');
   
 exception
when others then
dbms_output.put_line(rpad(p_label, 30) || 'BLOCKED: ' || substr(sqlerrm, 1, instr(sqlerrm || chr(10), chr(10)) - 1));
end;

begin
select id_assessment into v_ass from assessments
where code_module = 'AAA' and code_presentation = '2014J' and rownum = 1;

session_pkg.clear_user;          
try_change('no user set');
session_pkg.set_user('ADMIN1');  
try_change('ADMIN1 (not a lecturer)');
session_pkg.set_user('LEC_BBB'); 
try_change('LEC_BBB (wrong course)');
session_pkg.set_user('LEC_AAA'); 
try_change('LEC_AAA (own course)');

session_pkg.clear_user;

rollback;
end;
/


--history triggers
create or replace procedure log_history(
    p_table  in varchar2,
    p_key    in varchar2,
    p_action in varchar2,
    p_old    in varchar2,
    p_new    in varchar2
) as
begin
    insert into history (table_name, record_key, action, old_value, new_value, changed_by)
    values (p_table, p_key, p_action, p_old, p_new, session_pkg.get_user_id);
end;
/

-- 1. assessments: due_date changes (rules 11, 12)
create or replace trigger trg_hist_assessments
after update of due_date on assessments
for each row
when (old.due_date <> new.due_date)
begin
    log_history('ASSESSMENTS', 'assessment ' || :new.id_assessment, 'UPDATE',
     'due_date=' || to_char(:old.due_date, 'YYYY-MM-DD'), 'due_date=' || to_char(:new.due_date, 'YYYY-MM-DD'));
end;
/

-- 2. support: new cases and status/assignment changes (rule 5)
create or replace trigger trg_hist_support
after insert or update of status, assigned_to on support
for each row
begin
if inserting then
    log_history('SUPPORT', 'case ' || :new.case_id, 'INSERT', null,
      'status=' || :new.status || ', reason=' || :new.reason);
    else
        log_history('SUPPORT', 'case ' || :new.case_id, 'UPDATE',
        'status=' || nvl(:old.status, 'null') || ', assigned_to=' || nvl(to_char(:old.assigned_to), 'null'),
        'status=' || nvl(:new.status, 'null') || ', assigned_to=' || nvl(to_char(:new.assigned_to), 'null'));
    end if;
end;
/

-- 3. users: status and role changes (rule 3)
create or replace trigger trg_hist_users
after update of status, role_name on users
for each row
when (old.status <> new.status or old.role_name <> new.role_name)

begin
log_history('USERS', 'user ' || :new.username, 'UPDATE',
'status=' || nvl(:old.status, 'null') || ', role=' || nvl(:old.role_name, 'null'),
 'status=' || nvl(:new.status, 'null') || ', role=' || nvl(:new.role_name, 'null'));
end;
/

-- 4. submissions: score changes (rule 2)
create or replace trigger trg_hist_submissions
after update of score on submissions
for each row
begin
log_history('SUBMISSIONS', 'registration ' || :new.registration_id || ', assessment ' || :new.id_assessment, 'UPDATE',
 'score=' || nvl(to_char(:old.score), 'null'), 'score=' || nvl(to_char(:new.score), 'null'));
end;
/

-- testing history: deadline change by LEC_AAA, reactivation of LEC_GGG by ADMIN1
set serveroutput on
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
                             rpad(h.old_value || ' -> ' || h.new_value, 75) ||
                             rpad(nvl(h.username, 'SYSTEM'), 10) || h.at_time);
    end loop;

    session_pkg.clear_user;
    rollback;   
end;
/


