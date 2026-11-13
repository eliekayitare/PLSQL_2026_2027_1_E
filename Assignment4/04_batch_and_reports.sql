-- phase 3: batch processing and reports with cursors
-- author : Names: IRADUKUNDA Pacifique Id: 29752
-- ===========================================
-- 3.1--procedure: pr_recalculate_all_gpas
-- purpose: batch recalculates gpas for all active students with at least a minimum number of graded courses
-- parameters:
--   p_min_graded in number default 1
--   p_changed    out number
--   p_unchanged  out number
-- returns: count of changed and unchanged gpas through out parameters
-- rules: R7, R8, R9
-- ===========================================
set serveroutput on;

create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in number default 1,
    p_changed    out number,
    p_unchanged  out number
) is
    v_old_gpa    students.gpa%type;
    v_new_gpa    students.gpa%type;
    v_graded_cnt number;
begin
    -- initialize output counters
    p_changed := 0;
    p_unchanged := 0;

    -- cursor for loop over all active students
    for r_student in (
        select student_id 
        from students 
        where status = 'active'
    ) loop
        -- count how many graded courses this student has
        select count(*)
        into v_graded_cnt
        from enrollments
        where student_id = r_student.student_id
          and score is not null;

        -- check if student meets the minimum graded courses threshold
        if v_graded_cnt >= p_min_graded then
            -- recalculate gpa using pr_recalculate_gpa
            pr_recalculate_gpa(
                p_student_id => r_student.student_id,
                p_old_gpa    => v_old_gpa,
                p_new_gpa    => v_new_gpa
            );

            -- compare old and new gpa to tally results
            if nvl(v_old_gpa, -1) <> nvl(v_new_gpa, -1) then
                p_changed := p_changed + 1;
            else
                p_unchanged := p_unchanged + 1;
            end if;
        end if;
    end loop;
end pr_recalculate_all_gpas;
/

-- ===========================================
-- test the procedure (called twice as required)
-- ===========================================

declare
    v_chg  number;
    v_unch number;
begin
    dbms_output.put_line('--- test 1: default (p_min_graded => 1) ---');
    pr_recalculate_all_gpas(
        p_changed   => v_chg,
        p_unchanged => v_unch
    );
    dbms_output.put_line('changed: ' || v_chg || ', unchanged: ' || v_unch);

    dbms_output.put_line('--- test 2: named notation (p_min_graded => 3) ---');
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_chg,
        p_unchanged  => v_unch
    );
        
    dbms_output.put_line('changed: ' || v_chg || ', unchanged: ' || v_unch);
end;
/

-- ===========================================
-- check log results for gpa updates
-- ===========================================

select *
from registrar_log
where action = 'gpa_update'
order by log_id desc;

set serveroutput on;
set linesize 200;

-- ===========================================
-- 3.2--procedure: pr_course_report
-- purpose: generates a course report for a specific department or all departments
-- parameters:
--   p_department in varchar2 default null
-- returns: printed report via dbms_output
-- rules: r3, r6, r8, r9
-- ===========================================

create or replace procedure pr_course_report (
    p_department in varchar2 default null
) is
    -- explicit outer cursor over courses and departments
    cursor c_courses is
        select course_id, course_code, course_name, instructor, department
        from courses
        where p_department is null or department = p_department
        order by department, course_code;

    -- inner parameterized cursor over each course's enrollments
    cursor c_enrollments (cp_course_id number) is
        select score, grade
        from enrollments
        where course_id = cp_course_id;

    r_course             c_courses%rowtype;
    v_seats_left         number;
    v_graded_count       number;
    v_score_sum          number;
    v_avg_score          number;
    v_cnt_a              number;
    v_cnt_b              number;
    v_cnt_c              number;
    v_cnt_d              number;
    v_cnt_f              number;
    v_dept_total_courses number;
    v_current_dept       varchar2(100) := ' ';
begin
    dbms_output.put_line('================================================================================');
    dbms_output.put_line('                                    auca course report                                    ');
    dbms_output.put_line('================================================================================');

    if p_department is null then
        dbms_output.put_line('department filter: all departments');
    else
        dbms_output.put_line('department filter: ' || p_department);
    end if;

    dbms_output.put_line('--------------------------------------------------------------------------------');

    -- open explicit outer cursor
    open c_courses;
    loop
        fetch c_courses into r_course;
        exit when c_courses%notfound;

        -- print department header if it changes
        if nvl(r_course.department, 'general') <> v_current_dept then
            if v_current_dept <> ' ' then
                dbms_output.put_line('--------------------------------------------------------------------------------');
                dbms_output.put_line('department total courses: ' || v_dept_total_courses);
                dbms_output.put_line('--------------------------------------------------------------------------------');
            end if;
            v_current_dept := nvl(r_course.department, 'general');
            v_dept_total_courses := 0;
            dbms_output.put_line('department: ' || v_current_dept);
            dbms_output.put_line('--------------------------------------------------------------------------------');
        end if;

        v_dept_total_courses := v_dept_total_courses + 1;

        -- initialize metrics for the current course
        v_graded_count := 0;
        v_score_sum    := 0;
        v_cnt_a        := 0;
        v_cnt_b        := 0;
        v_cnt_c        := 0;
        v_cnt_d        := 0;
        v_cnt_f        := 0;

        -- get seats left using helper function fn_seats_left
        v_seats_left := fn_seats_left(r_course.course_id);

        -- loop through inner cursor for enrollments
        for r_enr in c_enrollments(r_course.course_id) loop
            if r_enr.score is not null then
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + r_enr.score;

                -- grade distribution counted with a case inside the inner loop
                case r_enr.grade
                    when 'a' then v_cnt_a := v_cnt_a + 1;
                    when 'b' then v_cnt_b := v_cnt_b + 1;
                    when 'c' then v_cnt_c := v_cnt_c + 1;
                    when 'd' then v_cnt_d := v_cnt_d + 1;
                    when 'f' then v_cnt_f := v_cnt_f + 1;
                    else null;
                end case;
            end if;
        end loop;

        -- calculate average score
        if v_graded_count > 0 then
            v_avg_score := round(v_score_sum / v_graded_count, 2);
        else
            v_avg_score := null;
        end if;

        -- print course details
        dbms_output.put_line(
            rpad(r_course.course_code, 10) || 
            rpad(substr(r_course.course_name, 1, 25), 27) || 
            ' | inst: ' || rpad(nvl(r_course.instructor, 'tba'), 12) ||
            ' | seats left: ' || rpad(nvl(to_char(v_seats_left), 'n/a'), 4) ||
            ' | graded: ' || rpad(to_char(v_graded_count), 3) ||
            ' | avg: ' || rpad(nvl(to_char(v_avg_score), 'n/a'), 6)
        );
        dbms_output.put_line(
            '    -> grade distribution [a: ' || v_cnt_a || 
            ', b: ' || v_cnt_b || 
            ', c: ' || v_cnt_c || 
            ', d: ' || v_cnt_d || 
            ', f: ' || v_cnt_f || ']'
        );
    end loop;

    -- close explicit outer cursor
    close c_courses;

    if v_current_dept <> ' ' then
        dbms_output.put_line('--------------------------------------------------------------------------------');
        dbms_output.put_line('department total courses: ' || v_dept_total_courses);
    end if;
    dbms_output.put_line('================================================================================');
end pr_course_report;
/

-- ===========================================
-- test the procedure
-- ===========================================

begin
    dbms_output.put_line('*** test 1: computer science (positional notation) ***');
    pr_course_report('computer science');
end;
/

begin
    dbms_output.put_line(chr(10) || '*** test 2: english (named notation) ***');
    pr_course_report(p_department => 'english');
end;
/

begin
    dbms_output.put_line(chr(10) || '*** test 3: all departments (no argument) ***');
    pr_course_report();
end;
/