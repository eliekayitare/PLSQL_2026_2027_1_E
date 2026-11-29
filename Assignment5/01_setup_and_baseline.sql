

--Phase 0: Setup and SQL Baseline
--0.1 Log table

--checking whether the table exists or not
select table_name 
from user_tables 
where table_name = 'REGISTRAR_LOG';

select column_name, data_type, nullable, data_default 
from user_tab_columns 
where table_name = 'REGISTRAR_LOG' 
order by column_id;

--checking the constraints
select constraint_name, search_condition 
from user_constraints 
where table_name = 'REGISTRAR_LOG' and constraint_type = 'C';

--0.2 SQL baseline (3 plain sql queries)
-- Tuition baseline
select s.student_id, s.first_name || ' ' || s.last_name as full_name, count(e.enrollment_id) as active_enrollments, nvl(sum(c.credits), 0) as total_credits, nvl(sum(c.credits), 0) * 150000 as tuition
from students s
left join enrollments e on s.student_id = e.student_id and e.status = 'Active'
left join courses c on e.course_id = c.course_id
where s.student_id between 1001 and 1010
group by s.student_id, s.first_name, s.last_name
order by s.student_id;

--Grade distribution
select c.course_code, count(case when e.score >= 90 then 1 end) as a_count, count(case when e.score >= 80 and e.score < 90 then 1 end) as b_count,
count(case when e.score >= 70 and e.score < 80 then 1 end) as c_count, count(case when e.score >= 60 and e.score < 70 then 1 end) as d_count,
count(case when e.score < 60 then 1 end) as f_count, count(case when e.score is null then 1 end) as ungraded_count
from courses c
join enrollments e on c.course_id = e.course_id and e.status = 'Active'
join departments d on c.department = d.department_name
where d.department_name = 'Computer Science'
group by c.course_code
order by c.course_code;

--Current objects
select object_name, object_type, status 
from user_objects 
where object_type in ('FUNCTION', 'PROCEDURE') 
order by object_type, object_name;


