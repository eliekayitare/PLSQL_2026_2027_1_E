
-- ==================================================
-- 01_setup_and_baseline
-- 02. SQL Baseline
-- 2.1. Tuition baseline
select s.student_id, s.first_name || ' ' || s.last_name as student_name,
count(e.enrollment_id) as active_enrollments,
nvl(sum(c.credits), 0) as total_credits,
nvl(sum(c.credits), 0) * 150000 as tuition
from students s
left join enrollments e
on s.student_id = e.student_id
and e.status = 'Active'
left join courses c
on e.course_id = c.course_id
where s.student_id between 1001 and 1010
group by s.student_id, s.first_name, s.last_name
order by s.student_id;

-- 2.2. Grades distribution baseline
select c.course_code, c.course_name,
sum(case
when e.score >= 90 then 1
else 0
end) as grade_a,
sum(case
when e.score >= 80 and e.score < 90 then 1
else 0
end) as grade_b,
sum(case
when e.score >= 70 and e.score < 80 then 1
else 0
end) as grade_c,
sum(case
when e.score >= 60 and e.score < 70 then 1
else 0 end) as grade_d,
sum(case 
when e.score < 60 then 1
else 0 end) as grade_f,
sum(case
when e.score is null then 1
else 0 end) as ungraded
from courses c
left join enrollments e
on c.course_id = e.course_id where c.department = 'Computer Science'
group by c.course_code, c.course_name
order by c.course_code;

-- 2.3. Current database baseline
select object_name, object_type, status, created, last_ddl_time
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- ======================================================