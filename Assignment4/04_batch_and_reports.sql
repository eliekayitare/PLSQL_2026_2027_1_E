-- ===========================================
-- PROCEDURE 1: PR_RECALCULATE_ALL_GPAS
-- PURPOSE: Recalculates GPAs for multiple active students.
--
-- PARAMETERS:
--   p_min_graded IN  - Minimum number of graded courses.
--   p_changed    OUT - Number of GPAs changed.
--   p_unchanged  OUT - Number of GPAs unchanged.
--
-- REQUIREMENTS: R7, R8
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace procedure pr_recalculate_all_gpas(
    p_min_graded in number default 1,
    p_changed out number,
    p_unchanged out number
)
is
    v_old_gpa number;
    v_new_gpa number;
begin
    -- initialize the counters
    p_changed := 0;
    p_unchanged := 0;

    -- process active students with enough graded courses
    for rec in (
        select s.student_id
        from students s
        where s.status = 'Active'
          and (
              select count(*)
              from enrollments e
              where e.student_id = s.student_id
                and e.score is not null
          ) >= p_min_graded
    )
    loop

        -- recalculate each student's gpa
        pr_recalculate_gpa(
            rec.student_id,
            v_old_gpa,
            v_new_gpa
        );

        -- count changed and unchanged gpas
        if nvl(v_old_gpa, -1) <> nvl(v_new_gpa, -1) then
            p_changed := p_changed + 1;
        else
            p_unchanged := p_unchanged + 1;
        end if;

    end loop;
end;
/

-- ===========================================
-- PROCEDURE 2: PR_COURSE_REPORT
-- PURPOSE: Generates a report for courses and their enrollments.
--
-- PARAMETERS:
--   p_department IN - Department to report (optional).
--
-- REQUIREMENTS: R6
-- AUTHOR: Mugisha Francois
-- STUDENT ID: 20251SEN149
-- ===========================================

create or replace procedure pr_course_report(
    p_department in varchar2 default null
)
is
    cursor c_courses is
        select course_id, course_code, course_name, instructor
        from courses
        where p_department is null
           or department = p_department
        order by course_code;
    cursor c_enrollments(p_course_id number) is
        select score
        from enrollments
        where course_id = p_course_id
          and status = 'Active';
          
    v_course c_courses%rowtype;
    v_score enrollments.score%type;
    v_seats_left number;
    v_enrollment_count number;
    v_graded_count number;
    v_total_score number;
    v_average_score number;
    
    v_a number;
    v_b number;
    v_c number;
    v_d number;
    v_f number;

    v_total_courses number := 0;
    v_total_enrollments number := 0;
    v_total_graded number := 0;

begin
    -- open the outer cursor
    open c_courses;

    loop
        fetch c_courses into v_course;
        exit when c_courses%notfound;
        
        -- initialize course counters
        v_enrollment_count := 0;
        v_graded_count := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        -- get seats remaining
        v_seats_left := fn_seats_left(v_course.course_id);

        -- open the inner parameterized cursor
        for rec in c_enrollments(v_course.course_id)
        loop
            v_enrollment_count := v_enrollment_count + 1;

            if rec.score is not null then
                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + rec.score;
                -- classify the score using case
                case
                    when rec.score >= 90 then
                        v_a := v_a + 1;
                    when rec.score >= 80 then
                        v_b := v_b + 1;
                    when rec.score >= 70 then
                        v_c := v_c + 1;
                    when rec.score >= 60 then
                        v_d := v_d + 1;
                    else
                        v_f := v_f + 1;
                end case;
            end if;
        end loop;
        -- calculate average score
if v_graded_count > 0 then
     v_average_score := round(
    v_total_score / v_graded_count, 2
            );
 else
   v_average_score := null;
 end if;
        -- display course report
dbms_output.put_line('--------------------------------');
dbms_output.put_line('course: ' || v_course.course_code);
dbms_output.put_line('name: ' || v_course.course_name);
dbms_output.put_line('instructor: ' || v_course.instructor);
dbms_output.put_line('seats left: ' || v_seats_left);
dbms_output.put_line('active enrollments: ' || v_enrollment_count);
dbms_output.put_line('graded students: ' || v_graded_count);
dbms_output.put_line('average score: ' || nvl(to_char(v_average_score), 'no grades'));
dbms_output.put_line('grade distribution:');
dbms_output.put_line('a: ' || v_a);
dbms_output.put_line('b: ' || v_b);
dbms_output.put_line('c: ' || v_c);
dbms_output.put_line('d: ' || v_d);
 dbms_output.put_line('f: ' || v_f);
-- update department totals
v_total_courses := v_total_courses + 1;
v_total_enrollments := v_total_enrollments + v_enrollment_count;
v_total_graded := v_total_graded + v_graded_count;
end loop;
close c_courses;
dbms_output.put_line('================================');
dbms_output.put_line('department total');
dbms_output.put_line('courses: ' || v_total_courses);
dbms_output.put_line('active enrollments: ' || v_total_enrollments);
dbms_output.put_line('graded students: ' || v_total_graded);
dbms_output.put_line('================================');

end;
/