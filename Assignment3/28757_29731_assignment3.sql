-- =========================================
-- TASK A1: SQL recap — students with graded enrollments
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Inner subquery aggregates each student's graded enrollments
-- (score IS NOT NULL), then filters to only those whose average
-- score is 85 or above using HAVING.
-- Outer query ranks the surviving rows with RANK() ordered by
-- average score descending.

select full_name, graded_courses, avg_score, highest_score, rank() over (order by avg_score desc) as score_rank
from (
    -- inner query: aggregate each student's graded enrollments
    select s.first_name || ' ' || s.last_name as full_name,
           count(*) as graded_courses,
           round(avg(e.score), 1) as avg_score,
           max(e.score) as highest_score
    from students s
    join enrollments e on s.student_id = e.student_id
    where e.score is not null
    group by s.student_id, s.first_name, s.last_name
    having round(avg(e.score), 1) >= 85
)
order by score_rank;











-- =========================================
-- TASK A2: PL/SQL basics course fill-rate report
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Uses a numeric FOR loop from course_id 101 to 115 (no cursors),
-- SELECT INTO to fetch each course, %TYPE variables, a CASE to label
-- fill rate, and IF counters to tally each label. Prints one line
-- per course, then the three totals.

set serveroutput on;

declare
    -- course columns, copied from the table's types via %TYPE
    v_course_code    courses.course_code%type;
    v_credits        courses.credits%type;
    v_max_students   courses.max_students%type;

    -- computed values for each course
    v_enrolled       number;
    v_fill_rate      number;
    v_label          varchar2(30);

    -- counters for each label
    v_low_count      number := 0;
    v_mod_count      number := 0;
    v_high_count     number := 0;

begin
    -- loop over every course id from 101 to 115
    for i in 101 .. 115 loop

        -- fetch the course's code, credits and capacity
        select course_code, credits, max_students
        into   v_course_code, v_credits, v_max_students
        from   courses
        where  course_id = i;

        -- count how many students are enrolled in this course
        select count(*)
        into   v_enrolled
        from   enrollments
        where  course_id = i;

        -- fill rate as a percentage, rounded to 1 decimal place
        v_fill_rate := round(v_enrolled / v_max_students * 100, 1);

        -- CASE to label the course by fill rate
        v_label := case
                     when v_fill_rate < 20 then 'Low Demand'
                     when v_fill_rate < 50 then 'Moderate Demand'
                     else                       'High Demand'
                   end;

        -- IF statements to increment the correct counter
        if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
        elsif v_label = 'Moderate Demand' then
            v_mod_count := v_mod_count + 1;
        else
            v_high_count := v_high_count + 1;
        end if;

        -- print one line per course
        dbms_output.put_line(
            'Course ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled || '/' || v_max_students ||
            ' | Fill: ' || v_fill_rate || '%' ||
            ' | ' || v_label
        );

    end loop;

    -- print the three counters after the loop
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Low Demand: ' || v_low_count);
    dbms_output.put_line('Moderate Demand: ' || v_mod_count);
    dbms_output.put_line('High Demand: ' || v_high_count);
end;
/