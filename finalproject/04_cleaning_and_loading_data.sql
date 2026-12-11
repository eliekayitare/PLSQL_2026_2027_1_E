
-- 04_clean_and_load.sql

-- Run order of this file:
--   1. log_reject          
--   2. load_courses
--   3. load_students
--   4. load_registration
--   5. load_assessments
--   6. create_student_accounts
--   7. load_submissions         
--   8. assign_lecturers
--   9. load_report
--  10. load_pkg

-- 1. helper procedure to log rejected rows

create or replace procedure log_reject(
    p_source in varchar2,
    p_raw    in varchar2,
    p_reason in varchar2
) as
begin
    insert into rejected_rows (source_table, raw_data, reason)
    values (p_source, p_raw, p_reason);
end;
/

-- 2. load courses

create or replace procedure load_courses is
    v_loaded     number := 0;
    v_rejected   number := 0;
    v_length_num number;
    v_start_date date;
    v_year       varchar2(4);
    v_term       varchar2(1);
    v_count      number;
    v_module     varchar2(100);
    v_pres       varchar2(100);
    v_len        varchar2(100);
    v_raw        varchar2(4000);
begin
    for rec in (select code_module, code_presentation, module_presentation_length
                from stag_courses) loop
        begin
            v_module := trim(rec.code_module);
            v_pres   := upper(trim(rec.code_presentation));
            v_len    := trim(rec.module_presentation_length);
            v_raw    := rec.code_module || ' | ' || rec.code_presentation
                        || ' | ' || rec.module_presentation_length;

            -- module is empty -> reject
            if v_module is null then
                log_reject('STAG_COURSES', v_raw, 'missing module code');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- presentation code is wrong -> reject
            if v_pres is null or not regexp_like(v_pres, '^[0-9]{4}[BJ]$') then
                log_reject('STAG_COURSES', v_raw, 'invalid presentation code');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- length is not a number > 0 -> reject
            if v_len is null or validate_conversion(v_len as number) = 0 then
                log_reject('STAG_COURSES', v_raw, 'invalid length (not a number)');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            v_length_num := to_number(v_len);
            if v_length_num <= 0 then
                log_reject('STAG_COURSES', v_raw, 'invalid length (must be > 0)');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- course already exists -> reject duplicate
            select count(*) into v_count from courses
            where code_module = v_module and code_presentation = v_pres;

            if v_count > 0 then
                log_reject('STAG_COURSES', v_raw, 'duplicate course');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- start date from year + B/J
            v_year := substr(v_pres, 1, 4);
            v_term := substr(v_pres, 5, 1);

            if v_term = 'B' then
                v_start_date := to_date('01-02-' || v_year, 'DD-MM-YYYY');   -- February
            else
                v_start_date := to_date('01-10-' || v_year, 'DD-MM-YYYY');   -- October
            end if;

            insert into courses (code_module, code_presentation, start_date, length_days)
            values (v_module, v_pres, v_start_date, v_length_num);

            v_loaded := v_loaded + 1;

        exception
            when others then
                log_reject('STAG_COURSES', v_raw, 'unexpected error: ' || sqlerrm);
                v_rejected := v_rejected + 1;
        end;
    end loop;

    dbms_output.put_line('Successfully loaded: ' || v_loaded);
    dbms_output.put_line('Rejected: ' || v_rejected);

    commit;
end;
/


-- 3. load students (one row per student, most recent presentation)

create or replace procedure load_students is
    v_loaded   number := 0;
    v_rejected number := 0;
    v_id_num   number;
    v_count    number;
    v_imd      varchar2(20);
    v_id       varchar2(100);
    v_gender   varchar2(100);
    v_dis      varchar2(100);
    v_raw      varchar2(4000);
begin
    for rec in (
        select * from (
            select s.*,
                   row_number() over (partition by id_student
                                      order by code_presentation desc,
                                               code_module desc) as rn
            from stag_studentinfo s
        )
        where rn = 1
    ) loop
        begin
            v_id     := trim(rec.id_student);
            v_gender := upper(trim(rec.gender));
            v_dis    := upper(trim(rec.disability));
            v_raw    := rec.code_module || ' | ' || rec.code_presentation || ' | ' ||
                        rec.id_student || ' | ' || rec.gender || ' | ' || rec.region || ' | ' ||
                        rec.highest_education || ' | ' || rec.imd_band || ' | ' ||
                        rec.age_band || ' | ' || rec.disability;

            -- id_student is missing or not a number -> reject
            if v_id is null or validate_conversion(v_id as number) = 0 then
                log_reject('STAG_STUDENTINFO', v_raw, 'missing or invalid id_student');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            v_id_num := to_number(v_id);

            -- gender is not M or F -> reject
            if v_gender is null or v_gender not in ('M', 'F') then
                log_reject('STAG_STUDENTINFO', v_raw, 'invalid gender');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- disability is not Y or N -> reject
            if v_dis is null or v_dis not in ('Y', 'N') then
                log_reject('STAG_STUDENTINFO', v_raw, 'invalid disability');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- imd_band '10-20' -> '10-20%'; null stays null
            if trim(rec.imd_band) = '10-20' then
                v_imd := '10-20%';
            else
                v_imd := trim(rec.imd_band);
            end if;

            -- duplicate id_student -> reject (safety check)
            select count(*) into v_count from students where id_student = v_id_num;
            if v_count > 0 then
                log_reject('STAG_STUDENTINFO', v_raw, 'duplicate student id');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- insert, user_id stays null for now
            insert into students (id_student, gender, region, highest_education,
                                  imd_band, age_band, disability, user_id)
            values (v_id_num, v_gender, trim(rec.region), trim(rec.highest_education),
                    v_imd, trim(rec.age_band), v_dis, null);

            v_loaded := v_loaded + 1;

        exception
            when others then
                log_reject('STAG_STUDENTINFO', v_raw, 'unexpected error: ' || sqlerrm);
                v_rejected := v_rejected + 1;
        end;
    end loop;

    dbms_output.put_line('Successfully loaded: ' || v_loaded);
    dbms_output.put_line('Rejected: ' || v_rejected);

    commit;
end;
/


-- 4. load registration (registration + info + course start date)

create or replace procedure load_registration is
    v_loaded       number := 0;
    v_rejected     number := 0;
    v_flagged      number := 0;
    v_id_num       number;
    v_credits_num  number;
    v_attempts_num number;
    v_date_reg     date;
    v_date_unreg   date;
    v_count        number;
    v_id           varchar2(100);
    v_module       varchar2(100);
    v_pres         varchar2(100);
    v_reg          varchar2(100);
    v_unreg        varchar2(100);
    v_credits      varchar2(100);
    v_attempts     varchar2(100);
    v_result       varchar2(100);
    v_raw          varchar2(4000);
begin
    for rec in (
        select r.id_student, r.code_module, r.code_presentation,
               r.date_registration, r.date_unregistration,
               i.id_student as info_id, i.num_of_prev_attempts,
               i.studied_credits, i.final_result, c.start_date
        from stag_studentregistration r
        left join stag_studentinfo i
               on r.id_student = i.id_student
              and r.code_module = i.code_module
              and r.code_presentation = i.code_presentation
        left join courses c
               on trim(r.code_module) = c.code_module
              and upper(trim(r.code_presentation)) = c.code_presentation
    ) loop
        begin
            -- reset per row, trim once, keep the full raw row
            v_attempts_num := null;
            v_date_reg     := null;
            v_date_unreg   := null;
            v_id       := trim(rec.id_student);
            v_module   := trim(rec.code_module);
            v_pres     := upper(trim(rec.code_presentation));
            v_reg      := trim(rec.date_registration);
            v_unreg    := trim(rec.date_unregistration);
            v_credits  := trim(rec.studied_credits);
            v_attempts := trim(rec.num_of_prev_attempts);
            v_result   := trim(rec.final_result);
            v_raw := rec.code_module || ' | ' || rec.code_presentation || ' | ' ||
                     rec.id_student || ' | ' || rec.date_registration || ' | ' ||
                     rec.date_unregistration || ' | ' || rec.num_of_prev_attempts || ' | '|| rec.studied_credits || ' | ' || rec.final_result;

            -- id_student is a number and exists in students
            if v_id is null or validate_conversion(v_id as number) = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid id_student');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            v_id_num := to_number(v_id);

            select count(*) into v_count from students where id_student = v_id_num;
            if v_count = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'student not found');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- the course exists in courses
            if rec.start_date is null then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'course not found');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- matching studentinfo row exists
            if rec.info_id is null then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'no matching studentinfo row');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- dates are empty or numbers
            if v_reg is not null and validate_conversion(v_reg as number) = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid date_registration');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            if v_unreg is not null and validate_conversion(v_unreg as number) = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid date_unregistration');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- credits > 0
            if v_credits is null or validate_conversion(v_credits as number) = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid studied_credits (not a number)');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            v_credits_num := to_number(v_credits);

            if v_credits_num <= 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid studied_credits (must be > 0)');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- attempts >= 0
            if v_attempts is not null and validate_conversion(v_attempts as number) = 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid num_of_prev_attempts');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            if v_attempts is not null then
                v_attempts_num := to_number(v_attempts);
                if v_attempts_num < 0 then
                    log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid num_of_prev_attempts (must be >= 0)');
                    v_rejected := v_rejected + 1;
                    continue;
                end if;
            end if;

            -- final_result is in the allowed list
            if v_result is null or v_result not in ('Pass', 'Fail', 'Withdrawn', 'Distinction') then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'invalid final_result');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- no duplicate registration
            select count(*) into v_count from registration
            where id_student = v_id_num and code_module = v_module and code_presentation = v_pres;

            if v_count > 0 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'duplicate registration');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- convert dates (null stays null)
            if v_reg is not null then
                v_date_reg := rec.start_date + to_number(v_reg);
            end if;

            if v_unreg is not null then
                v_date_unreg := rec.start_date + to_number(v_unreg);
            end if;

            -- flag outliers, but keep the row (no continue)
            if v_credits_num > 300 then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'outlier: studied_credits > 300 (row kept)');
                v_flagged := v_flagged + 1;
            end if;

            insert into registration (id_student, code_module, code_presentation,
                                      date_registration, date_unregistration,
                                      num_of_prev_attempts, studied_credits, final_result)
            values (v_id_num, v_module, v_pres, v_date_reg, v_date_unreg,
                    v_attempts_num, v_credits_num, v_result);

            v_loaded := v_loaded + 1;

        exception
            when others then
                log_reject('STAG_STUDENTREGISTRATION', v_raw, 'unexpected error: ' || sqlerrm);
                v_rejected := v_rejected + 1;
        end;
    end loop;

    dbms_output.put_line('Successfully loaded: ' || v_loaded);
    dbms_output.put_line('Rejected: ' || v_rejected);
    dbms_output.put_line('Flagged as outliers (kept): ' || v_flagged);

    commit;
end;
/



-- 5. load assessments (due day -> due date, missing exam dates fixed)

create or replace procedure load_assessments is
    v_loaded        number := 0;
    v_rejected      number := 0;
    v_fixed         number := 0;
    v_id_assess_num number;
    v_due_day_num   number;
    v_weight_num    number;
    v_due_date      date;
    v_count         number;
    v_raw           varchar2(4000);
    v_was_fixed     boolean;
begin
    -- left join to courses so missing courses are detected, not silently dropped
    for rec in (
        select a.id_assessment, a.code_module, a.code_presentation,
               a.assessment_type, a.assessment_date, a.weight,
               c.start_date, c.length_days
        from stag_assessments a
        left join courses c
               on trim(upper(a.code_module)) = c.code_module
              and trim(upper(a.code_presentation)) = c.code_presentation
    ) loop
        begin
            v_raw := rec.id_assessment || ' | ' || rec.code_module || ' | ' || rec.code_presentation
                     || ' | ' || rec.assessment_type || ' | ' || rec.assessment_date || ' | ' || rec.weight;

            -- reset variables
            v_due_day_num := null;
            v_weight_num  := null;
            v_was_fixed   := false;

            -- id_assessment is a number
            if rec.id_assessment is null or validate_conversion(trim(rec.id_assessment) as number) = 0 then
                log_reject('STAG_ASSESSMENTS', v_raw, 'invalid id_assessment');
                v_rejected := v_rejected + 1;
                continue;
            end if;
            v_id_assess_num := to_number(trim(rec.id_assessment));

            -- the course exists
            if rec.start_date is null then
                log_reject('STAG_ASSESSMENTS', v_raw, 'course not found');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- the type is TMA, CMA or Exam
            if rec.assessment_type is null or trim(rec.assessment_type) not in ('TMA', 'CMA', 'Exam') then
                log_reject('STAG_ASSESSMENTS', v_raw, 'invalid assessment_type');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- the weight is a number from 0 to 100
            if rec.weight is null or validate_conversion(trim(rec.weight) as number) = 0 then
                log_reject('STAG_ASSESSMENTS', v_raw, 'invalid weight (not a number)');
                v_rejected := v_rejected + 1;
                continue;
            end if;
            v_weight_num := to_number(trim(rec.weight));
            if v_weight_num < 0 or v_weight_num > 100 then
                log_reject('STAG_ASSESSMENTS', v_raw, 'invalid weight (must be 0-100)');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            -- due day
            if rec.assessment_date is null or trim(rec.assessment_date) is null then
                if trim(rec.assessment_type) = 'Exam' then
                    -- OULAD: a missing exam date means the end of the last week
                    v_due_day_num := rec.length_days;
                    v_was_fixed   := true;
                else
                    log_reject('STAG_ASSESSMENTS', v_raw, 'missing date for non-exam');
                    v_rejected := v_rejected + 1;
                    continue;
                end if;
            else
                if validate_conversion(trim(rec.assessment_date) as number) = 0 then
                    log_reject('STAG_ASSESSMENTS', v_raw, 'invalid due day (not a number)');
                    v_rejected := v_rejected + 1;
                    continue;
                end if;
                v_due_day_num := to_number(trim(rec.assessment_date));
            end if;

            -- no duplicate id_assessment
            select count(*) into v_count from assessments where id_assessment = v_id_assess_num;
            if v_count > 0 then
                log_reject('STAG_ASSESSMENTS', v_raw, 'duplicate assessment id');
                v_rejected := v_rejected + 1;
                continue;
            end if;

            v_due_date := rec.start_date + v_due_day_num;

            -- log the fix only now, when the row is definitely being kept
            if v_was_fixed then
                log_reject('STAG_ASSESSMENTS', v_raw, 'missing exam date, set to end of course (row kept)');
                v_fixed := v_fixed + 1;
            end if;

            insert into assessments (id_assessment, code_module, code_presentation,
                                     assessment_type, due_day, due_date, weight)
            values (v_id_assess_num, trim(upper(rec.code_module)), trim(upper(rec.code_presentation)),
                    trim(rec.assessment_type), v_due_day_num, v_due_date, v_weight_num);

            v_loaded := v_loaded + 1;

        exception
            when others then
                log_reject('STAG_ASSESSMENTS', v_raw, 'unexpected error: ' || sqlerrm);
                v_rejected := v_rejected + 1;
        end;
    end loop;

    dbms_output.put_line('Successfully loaded: ' || v_loaded);
    dbms_output.put_line('Rejected: ' || v_rejected);
    dbms_output.put_line('Fixed (missing exam date): ' || v_fixed);

    commit;
end;
/


-- 6. one user account per student, then link them

create or replace procedure create_student_accounts is
    v_created number := 0;
    v_linked  number := 0;
begin
    -- statement 1: create the accounts
    insert into users (username, full_name, email, role_name, status, created_by)
    select 'STU_' || s.id_student, 'Student ' || s.id_student, null, 'STUDENT', 'ACTIVE',
           (select user_id from users where username = 'ADMIN1')
    from students s
    where s.user_id is null
      and not exists (select 1 from users u where u.username = 'STU_' || s.id_student);

    v_created := sql%rowcount;

    -- statement 2: link them
    update students s
    set user_id = (select u.user_id from users u
                   where u.username = 'STU_' || s.id_student)
    where s.user_id is null;

    v_linked := sql%rowcount;

    dbms_output.put_line('Accounts created: ' || v_created);
    dbms_output.put_line('Students linked: ' || v_linked);

    commit;

exception
    when others then
        dbms_output.put_line('Error: ' || sqlerrm);
        rollback;
end;
/


-- 7. load submissions

create or replace procedure load_submissions is
    cursor c_src is
        select sa.id_student, sa.id_assessment, sa.date_submitted, sa.is_banked, sa.score,
               a.id_assessment as a_id, a.due_date,
               r.registration_id, r.date_unregistration,
               c.start_date
        from stag_studentassessment sa
        left join assessments a  on a.id_assessment = to_number(sa.id_assessment default null on conversion error)
        left join registration r on r.id_student = to_number(sa.id_student default null on conversion error)
                                and r.code_module = a.code_module
                                and r.code_presentation = a.code_presentation
        left join courses c      on c.code_module = a.code_module
                                and c.code_presentation = a.code_presentation;

    type t_src is table of c_src%rowtype;
    v_rows t_src;

    -- collections for good rows (one per submissions column)
    type t_num  is table of number;
    type t_date is table of date;
    type t_chr  is table of varchar2(1);
    g_reg   t_num  := t_num();
    g_ass   t_num  := t_num();
    g_day   t_num  := t_num();
    g_sdate t_date := t_date();
    g_score t_num  := t_num();
    g_bank  t_chr  := t_chr();
    g_late  t_chr  := t_chr();
    g_days  t_num  := t_num();

    -- collections for rejects
    type t_txt is table of varchar2(4000);
    r_raw    t_txt := t_txt();
    r_reason t_txt := t_txt();

    v_loaded   number := 0;
    v_rejected number := 0;
    v_banked   number := 0;
    v_raw      varchar2(4000);

    -- working variables
    v_score_num   number;
    v_sub_date    date;
    v_is_late     char(1);
    v_days_late   number;
    v_banked_char char(1);

    -- error raised by FORALL ... SAVE EXCEPTIONS when some rows fail
    e_bulk_errors exception;
    pragma exception_init(e_bulk_errors, -24381);
    v_failed number := 0;
begin
    open c_src;
    loop
        fetch c_src bulk collect into v_rows limit 5000;

        for i in 1 .. v_rows.count loop
            v_raw := v_rows(i).id_student || ' | ' || v_rows(i).id_assessment || ' | ' ||
                     v_rows(i).date_submitted || ' | ' || v_rows(i).is_banked || ' | ' || v_rows(i).score;

            -- assessment exists
            if v_rows(i).a_id is null then
                r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                r_reason.extend; r_reason(r_reason.count) := 'assessment not found';
                continue;
            end if;

            -- registration exists in the assessment's course (rule 1)
            if v_rows(i).registration_id is null then
                r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                r_reason.extend; r_reason(r_reason.count) := 'student not registered for this course';
                continue;
            end if;

            -- date_submitted is a number
            if v_rows(i).date_submitted is null
               or validate_conversion(trim(v_rows(i).date_submitted) as number) = 0 then
                r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                r_reason.extend; r_reason(r_reason.count) := 'invalid or missing date_submitted';
                continue;
            end if;

            -- is_banked is 0 or 1
            if v_rows(i).is_banked is null or trim(v_rows(i).is_banked) not in ('0', '1') then
                r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                r_reason.extend; r_reason(r_reason.count) := 'invalid is_banked';
                continue;
            end if;

            if trim(v_rows(i).is_banked) = '1' then
                v_banked_char := 'Y';
            else
                v_banked_char := 'N';
            end if;

            -- score: empty -> keep null; else must be a number 0-100 (rule 2)
            if v_rows(i).score is null or trim(v_rows(i).score) is null then
                v_score_num := null;
            elsif validate_conversion(trim(v_rows(i).score) as number) = 0 then
                r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                r_reason.extend; r_reason(r_reason.count) := 'invalid score (not a number)';
                continue;
            else
                v_score_num := to_number(trim(v_rows(i).score));
                if v_score_num < 0 or v_score_num > 100 then
                    r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                    r_reason.extend; r_reason(r_reason.count) := 'invalid score (must be 0-100)';
                    continue;
                end if;
            end if;

            -- submitted date
            v_sub_date := v_rows(i).start_date + to_number(trim(v_rows(i).date_submitted));

            -- not banked and submitted after unregistering -> reject (rule 6)
            if v_banked_char = 'N' and v_rows(i).date_unregistration is not null then
                if v_sub_date > v_rows(i).date_unregistration then
                    r_raw.extend;    r_raw(r_raw.count)       := v_raw;
                    r_reason.extend; r_reason(r_reason.count) := 'submitted after unregistering (rule 6)';
                    continue;
                end if;
            end if;

            -- lateness (rules 7 and 8): banked -> N/0; else compare with due_date
            if v_banked_char = 'Y' then
                v_is_late   := 'N';
                v_days_late := 0;
                v_banked    := v_banked + 1;
            elsif v_sub_date > v_rows(i).due_date then
                v_is_late   := 'Y';
                v_days_late := v_sub_date - v_rows(i).due_date;
            else
                v_is_late   := 'N';
                v_days_late := 0;
            end if;

            -- good row -> add to the collections
            g_reg.extend;   g_reg(g_reg.count)     := v_rows(i).registration_id;
            g_ass.extend;   g_ass(g_ass.count)     := v_rows(i).a_id;
            g_day.extend;   g_day(g_day.count)     := to_number(trim(v_rows(i).date_submitted));
            g_sdate.extend; g_sdate(g_sdate.count) := v_sub_date;
            g_score.extend; g_score(g_score.count) := v_score_num;
            g_bank.extend;  g_bank(g_bank.count)   := v_banked_char;
            g_late.extend;  g_late(g_late.count)   := v_is_late;
            g_days.extend;  g_days(g_days.count)   := v_days_late;
        end loop;

        -- insert good rows; SAVE EXCEPTIONS keeps going if some rows fail
        begin
            forall i in 1 .. g_reg.count save exceptions
                insert into submissions (registration_id, id_assessment, submitted_day, submitted_date,
                                         score, is_banked, is_late, days_late)
                values (g_reg(i), g_ass(i), g_day(i), g_sdate(i),
                        g_score(i), g_bank(i), g_late(i), g_days(i));
        exception
            when e_bulk_errors then
                -- log each failed row with its Oracle error message
                for j in 1 .. sql%bulk_exceptions.count loop
                    v_failed := v_failed + 1;
                    log_reject('STAG_STUDENTASSESSMENT',
                               'registration_id ' || g_reg(sql%bulk_exceptions(j).error_index) ||
                               ' | assessment ' || g_ass(sql%bulk_exceptions(j).error_index),
                               'insert failed: ' || sqlerrm(-sql%bulk_exceptions(j).error_code));
                end loop;
        end;

        -- insert rejected rows
        forall i in 1 .. r_raw.count
            insert into rejected_rows (source_table, raw_data, reason)
            values ('STAG_STUDENTASSESSMENT', r_raw(i), r_reason(i));

        v_loaded   := v_loaded + g_reg.count - v_failed;
        v_rejected := v_rejected + v_failed;
        v_failed   := 0;
        v_rejected := v_rejected + r_raw.count;

        -- empty the collections for the next batch
        g_reg.delete;   g_ass.delete;   g_day.delete;  g_sdate.delete;
        g_score.delete; g_bank.delete;  g_late.delete; g_days.delete;
        r_raw.delete;   r_reason.delete;

        exit when c_src%notfound;   -- after processing, so the last partial batch isn't skipped
    end loop;
    close c_src;

    dbms_output.put_line('Successfully loaded: ' || v_loaded);
    dbms_output.put_line('Rejected: ' || v_rejected);
    dbms_output.put_line('Banked (not counted as late): ' || v_banked);

    commit;
end;
/


-- 8. assign each module's lecturer to every presentation of it

create or replace procedure assign_lecturers is
    v_assigned number := 0;
    v_missing  number := 0;
begin
    update courses c
    set lecturer_id = (select u.user_id from users u
                       where u.username = 'LEC_' || c.code_module)
    where exists (select 1 from users u where u.username = 'LEC_' || c.code_module);

    v_assigned := sql%rowcount;
    dbms_output.put_line('Courses assigned: ' || v_assigned);

    select count(*) into v_missing from courses where lecturer_id is null;
    dbms_output.put_line('Courses without a lecturer: ' || v_missing);

    commit;

exception
    when others then
        dbms_output.put_line('Error: ' || sqlerrm);
        rollback;
end;
/


-- 9. load report: loaded, rejected, kept-with-a-note, check

create or replace procedure load_report is
    v_n          number;
    v_no_rejects number := 0;
    v_no_kept    number := 0;
    v_staging    number;
    v_loaded     number;
    v_rejected   number;

    -- real rejects: rows that were NOT loaded
    cursor c_rejects is
        select source_table, reason, count(*) as n
        from rejected_rows
        where reason not like '%(row kept)%'
        group by source_table, reason
        order by source_table, reason;

    -- kept but noted: rows that WERE loaded with a note
    cursor c_kept is
        select source_table, reason, count(*) as n
        from rejected_rows
        where reason like '%(row kept)%'
        group by source_table, reason
        order by source_table, reason;

    -- small helper to print one "label  number" line
    procedure line(p_label varchar2, p_n number) is
    begin
        dbms_output.put_line('  ' || rpad(p_label, 30) || lpad(to_char(p_n), 10));
    end;
begin
    dbms_output.put_line('==== LOAD REPORT ====');

    -- LOADED
    dbms_output.put_line('LOADED');
    select count(*) into v_n from courses;       line('courses', v_n);
    select count(*) into v_n from students;      line('students', v_n);
    select count(*) into v_n from registration;  line('registration', v_n);
    select count(*) into v_n from assessments;   line('assessments', v_n);
    select count(*) into v_n from submissions;   line('submissions', v_n);
    select count(*) into v_n from users where role_name = 'STUDENT';
    line('student accounts', v_n);

    -- REJECTED
    dbms_output.put_line(rpad('-', 90, '-'));
    dbms_output.put_line('REJECTED');
    for r in c_rejects loop
        dbms_output.put_line('  ' || rpad(r.source_table, 26) || rpad(r.reason, 55) || lpad(r.n, 8));
        v_no_rejects := v_no_rejects + 1;
    end loop;
    if v_no_rejects = 0 then
        dbms_output.put_line('  (none)');
    end if;

    -- KEPT BUT NOTED
    dbms_output.put_line(rpad('-', 90, '-'));
    dbms_output.put_line('KEPT BUT NOTED');
    for r in c_kept loop
        dbms_output.put_line('  ' || rpad(r.source_table, 26) || rpad(r.reason, 55) || lpad(r.n, 8));
        v_no_kept := v_no_kept + 1;
    end loop;
    if v_no_kept = 0 then
        dbms_output.put_line('  (none)');
    end if;

    -- CHECK: no submission rows lost
    dbms_output.put_line(rpad('-', 90, '-'));
    dbms_output.put_line('CHECK');

    select count(*) into v_staging from stag_studentassessment;
    select count(*) into v_loaded from submissions;
    select count(*) into v_rejected from rejected_rows
    where source_table = 'STAG_STUDENTASSESSMENT' and reason not like '%(row kept)%';

    if v_loaded + v_rejected = v_staging then
        dbms_output.put_line('submissions: ' || v_loaded || ' + ' || v_rejected || ' = ' || v_staging || ' (staging) OK');
    else
        dbms_output.put_line('submissions: ' || v_loaded || ' + ' || v_rejected || ' <> ' || v_staging || ' (staging) MISMATCH');
    end if;

    dbms_output.put_line('==== END REPORT ====');
end;
/



-- 10. load_pkg: rebuild everything with one command

create or replace package load_pkg is
    procedure load_all;
    procedure reset_all;
end load_pkg;
/

create or replace package body load_pkg is

    procedure reset_all is
    begin
        -- clear student user links first so the student users can be deleted
        update students set user_id = null;
        delete from history;
        delete from users where role_name = 'STUDENT';

        -- delete in reverse dependency order (child tables first)
        delete from submissions;
        delete from reminders;
        delete from support;
        delete from predictions;
        delete from assessments;
        delete from registration;
        delete from students;
        delete from courses;
        delete from rejected_rows;

        commit;
        dbms_output.put_line('All loaded data cleared. Seed data preserved.');

    exception
        when others then
            rollback;
            dbms_output.put_line('Reset failed: ' || sqlerrm);
            raise;
    end reset_all;

    procedure load_all is
    begin
        load_courses;
        load_students;
        load_registration;
        load_assessments;
        create_student_accounts;
        
        execute immediate 'alter trigger trg_auto_support disable';
        load_submissions;
        execute immediate 'alter trigger trg_auto_support enable';
        
        assign_lecturers;

        -- demo setup: STU_6516 (AAA-2014J) inactive, for the rule 3 demo
        update users set status = 'INACTIVE' where username = 'STU_6516';
        commit;

        load_report;
    end load_all;

end load_pkg;
/


-- ============================================================
-- Running this file only (re)creates the procedures and the package in order to load everything from scratch, run:

set serveroutput on
 exec load_pkg.reset_all;
exec load_pkg.load_all;
