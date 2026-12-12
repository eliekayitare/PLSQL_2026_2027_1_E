-- 07_views.sql
-- DeadlineRescue: views for questions in the proposal, will be needed for the notebook (charts, findings and prediction) and the AI feature

-- Q1: upcoming assessments in the next 7 days
create or replace view v_upcoming_deadlines as
with t as (select fn_today as today from dual)
select a.code_module, a.code_presentation, a.code_module || '-' || a.code_presentation as course,
a.id_assessment, a.assessment_type, a.weight, a.due_date, a.due_date - t.today as days_left,
 (select count(*) from registration r
    where r.code_module = a.code_module and r.code_presentation = a.code_presentation
          and (r.date_unregistration is null or r.date_unregistration > t.today)) as active_students,
       (select count(*) from submissions s
        where s.id_assessment = a.id_assessment and s.submitted_date <= t.today) as submitted_so_far
from t
cross join assessments a
where a.due_date between t.today and t.today + 7;


-- Q2 and Q4: progress per student per course
create or replace view v_student_progress as
with t as (select fn_today as today from dual)

select r.registration_id, r.id_student, 'STU_' || r.id_student as username,
 r.code_module, r.code_presentation, r.code_module || '-' || r.code_presentation  as course,
 case when t.today between c.start_date and c.start_date + c.length_days then 'RUNNING' else 'FINISHED' end as course_status,
 count(a.id_assessment) as due_so_far, count(s.submission_id) as submitted, sum(case when s.is_late = 'Y' then 1 else 0 end) as late,
 count(a.id_assessment) - count(s.submission_id) as missing, round(avg(s.score), 1)  as avg_score,
 case when count(a.id_assessment) - count(s.submission_id) >= 1
  or sum(case when s.is_late = 'Y' then 1 else 0 end) >= 2  or nvl(round(avg(s.score), 1), 100) < 40
    then 'FALLING BEHIND' else 'ON TRACK' end as verdict
from t
cross join registration r
join courses c on c.code_module = r.code_module and c.code_presentation = r.code_presentation
join assessments a on a.code_module = r.code_module
 and a.code_presentation = r.code_presentation and a.assessment_type = 'TMA' and a.weight > 0 and a.due_date < t.today   

left join submissions s on s.registration_id = r.registration_id and s.id_assessment = a.id_assessment and s.submitted_date <= t.today
where (r.date_unregistration is null or r.date_unregistration > t.today)
group by r.registration_id, r.id_student, r.code_module, r.code_presentation, c.start_date, c.length_days, t.today;

-- q5 frequent late submitters (with has_open_case)
create or replace view v_late_submitters as
with t as (select fn_today as today from dual)

select r.registration_id, r.id_student, 'STU_' || r.id_student  as username,
 r.code_module || '-' || r.code_presentation  as course, count(*)  as late_count,
round(avg(s.days_late), 1)  as avg_days_late, max(s.days_late)  as max_days_late,
 (select case when count(*) > 0 then 'Y' else 'N' end
from support p 
 where p.registration_id = r.registration_id and p.status in ('OPEN', 'IN_PROGRESS')) as has_open_case
 from t
cross join registration r
join submissions s on s.registration_id = r.registration_id and s.submitted_date <= t.today and s.is_late = 'Y'
join assessments a on a.id_assessment = s.id_assessment and a.assessment_type = 'TMA' and a.weight > 0
where (r.date_unregistration is null or r.date_unregistration > t.today)
group by r.registration_id, r.id_student, r.code_module, r.code_presentation;


-- q3 reminders by status
create or replace view v_reminder_status as
select m.status, a.code_module || '-' || a.code_presentation  as course,
count(*) as reminders, min(m.remind_date) as first_remind_date, max(m.remind_date) as last_remind_date
from reminders m
join assessments a on a.id_assessment = m.id_assessment
group by m.status, a.code_module, a.code_presentation;

-- historical: late rate per course
create or replace view v_course_lateness as
select a.code_module, a.code_presentation,
  a.code_module || '-' || a.code_presentation  as course, count(*)  as submissions,
 sum(case when s.is_late = 'Y' then 1 else 0 end) as late,
round(100 * avg(case when s.is_late = 'Y' then 1 else 0 end), 1) as late_pct,
round(avg(case when s.is_late = 'Y' then s.days_late end), 1)  as avg_days_late_when_late,
round(avg(s.score), 1) as avg_score

from submissions s
join assessments a on a.id_assessment = s.id_assessment
where a.assessment_type = 'TMA' and a.weight > 0 and s.is_banked = 'N'
group by a.code_module, a.code_presentation;

-- historical: late rate per assessment type
create or replace view v_lateness_by_type as
select a.assessment_type, count(*) as submissions, sum(case when s.is_late = 'Y' then 1 else 0 end) as late,
round(100 * avg(case when s.is_late = 'Y' then 1 else 0 end), 1) as late_pct,
round(avg(case when s.is_late = 'Y' then s.days_late end), 1) as avg_days_late_when_late,
round(avg(s.score), 1) as avg_score
from submissions s
join assessments a on a.id_assessment = s.id_assessment
where a.weight > 0 and s.is_banked = 'N'
group by a.assessment_type;

-- historical: late rate by student profile (with gender included)
create or replace view v_lateness_by_profile as
with base as (
select st.age_band, st.imd_band, st.highest_education, st.disability, st.gender, s.is_late, s.score
from submissions s
join assessments a  on a.id_assessment = s.id_assessment
join registration r on r.registration_id = s.registration_id
join students st    on st.id_student = r.id_student
where a.assessment_type ='TMA' and a.weight > 0 and s.is_banked = 'N')

select 'age_band' as dimension, age_band as value, count(*) as submissions,
round(100 * avg(case when is_late = 'Y' then 1 else 0 end), 1) as late_pct, round(avg(score), 1) as avg_score
from base 
group by age_band
union all

select 'imd_band', nvl(imd_band, 'unknown'), count(*), round(100 * avg(case when is_late = 'Y' then 1 else 0 end), 1), round(avg(score), 1)
from base 
group by imd_band

union all

select 'highest_education', highest_education, count(*), round(100 * avg(case when is_late = 'Y' then 1 else 0 end), 1), round(avg(score), 1)
from base 
group by highest_education

union all

select 'disability', disability, count(*), round(100 * avg(case when is_late = 'Y' then 1 else 0 end), 1), round(avg(score), 1)
from base 
group by disability

union all

select 'gender', gender, count(*), round(100 * avg(case when is_late = 'Y' then 1 else 0 end), 1), round(avg(score), 1)
from base 
group by gender;


-- historical: per assessment, in order within its course (prediction input)
create or replace view v_assessment_history as

select a.code_module, a.code_presentation, a.code_module || '-' || a.code_presentation  as course,
a.id_assessment,  a.assessment_type, a.weight, a.due_date, a.due_day,
row_number() over (partition by a.code_module, a.code_presentation order by a.due_date, a.id_assessment) as assessment_no,
count(s.submission_id) as submissions, sum(case when s.is_late = 'Y' then 1 else 0 end) as late,
 round(100 * avg(case when s.submission_id is null then null when s.is_late = 'Y' then 1 else 0 end), 1) as late_pct,
round(avg(s.score), 1)  as avg_score

from assessments a
left join submissions s on s.id_assessment = a.id_assessment and s.is_banked = 'N'
where a.assessment_type = 'TMA' and a.weight > 0
group by a.code_module, a.code_presentation, a.id_assessment, a.assessment_type, a.weight, a.due_date, a.due_day;

-- risk predictions written by the notebook (section 4), with readable names
create or replace view v_risk_predictions as
select p.prediction_id, r.registration_id,
 'STU_' || r.id_student  as username, r.code_module || '-' || r.code_presentation as course,
 p.method, p.predicted_value, p.risk_level, p.predicted_at
from predictions p
join registration r on r.registration_id = p.registration_id;