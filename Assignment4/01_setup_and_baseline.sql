-- ===========================================
-- PHASE 0.2 (a): Capacity overview
-- Purpose : seats, active enrollments and fill rate for every course
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
select c.course_code,
       c.course_name,
       c.max_students,
       count(e.enrollment_id)                                   as active_enrollments,
       c.max_students - count(e.enrollment_id)                  as seats_left,
       round(count(e.enrollment_id) / c.max_students * 100, 1)  as fill_rate_pct
from courses c
left join enrollments e
       on e.course_id = c.course_id
      and e.status = 'Active'
group by c.course_id, c.course_code, c.course_name, c.max_students
order by fill_rate_pct desc;

-- ===========================================
-- PHASE 0.2 (b): GPA check
-- Purpose : students whose stored GPA differs from the R7 GPA by more than 0.5
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
select s.student_id,
       s.first_name || ' ' || s.last_name        as student_name,
       s.gpa                                     as stored_gpa,
       least(round(avg(e.score) / 25, 2), 4)     as r7_gpa
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - least(round(avg(e.score) / 25, 2), 4)) > 0.5
order by s.student_id;

-- ===========================================
-- PHASE 0.2 (c): Waiting for grades
-- Purpose : students with at least one enrollment that has no score yet
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select s.student_id,
       s.first_name || ' ' || s.last_name  as student_name,
       (select count(*)
        from   enrollments e2
        where  e2.student_id = s.student_id
        and    e2.score is null)            as ungraded_courses
from students s
where exists (select 1
              from   enrollments e
              where  e.student_id = s.student_id
              and    e.score is null)
order by ungraded_courses desc, s.student_id;