set serveroutput on;
set define off;

-- =========================================================================
-- PHASE 3: BATCH PROCESSING AND REPORTS (`04_batch_and_reports.sql`)
-- Author : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================

-- -------------------------------------------------------------------------
-- 3.1: pr_recalculate_all_gpas
-- -------------------------------------------------------------------------
create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in number default 1,
    p_changed    out number,
    p_unchanged  out number
) is
    cursor c_active_students is
        select student_id, gpa
        from students
        where status = 'Active';

    v_graded_count number;
    v_old_gpa      number;
    v_new_gpa      number;
begin
    p_changed   := 0;
    p_unchanged := 0;

    for r_stu in c_active_students loop
        -- Check how many graded courses this student has
        select count(*) into v_graded_count
        from enrollments
        where student_id = r_stu.student_id
          and score is not null;

        if v_graded_count >= p_min_graded then
            pr_recalculate_gpa(r_stu.student_id, v_old_gpa, v_new_gpa);
            if nvl(v_old_gpa, -1) <> v_new_gpa then
                p_changed := p_changed + 1;
            else
                p_unchanged := p_unchanged + 1;
            end if;
        end if;
    end loop;
exception
    when others then
        raise_application_error(-20010, 'Error in batch GPA recalculation: ' || sqlerrm);
end pr_recalculate_all_gpas;
/

-- -------------------------------------------------------------------------
-- 3.2: pr_course_report
-- -------------------------------------------------------------------------
create or replace procedure pr_course_report (
    p_department in varchar2 default null
) is
    cursor c_courses is
        select course_id, course_code, course_name, instructor
        from courses
        where (
            p_department is null 
            or upper(department) like '%' || upper(p_department) || '%'
            or upper(course_name) like '%' || upper(p_department) || '%'
            or upper(course_code) like '%' || upper(p_department) || '%'
        )
        order by course_code;

    cursor c_enrollments (cp_course_id number) is
        select score
        from enrollments
        where course_id = cp_course_id;

    v_seats_left   number;
    v_graded_count number;
    v_score_sum    number;
    v_avg_score    number;
    v_grade_a      number;
    v_grade_b      number;
    v_grade_c      number;
    v_grade_d      number;
    v_grade_f      number;
    v_total_courses number := 0;
begin
    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('COURSE REPORT ' || nvl('(' || p_department || ')', '(All Departments)'));
    dbms_output.put_line('-------------------------------------------------------------------------');
    dbms_output.put_line(rpad('CODE', 8) || rpad('COURSE NAME', 28) || rpad('SEATS', 7) || rpad('GRD', 5) || rpad('AVG', 7) || 'DISTRIBUTION (A/B/C/D/F)');
    dbms_output.put_line('-------------------------------------------------------------------------');

    for r_crs in c_courses loop
        v_seats_left   := fn_seats_left(r_crs.course_id);
        v_graded_count := 0;
        v_score_sum    := 0;
        v_grade_a      := 0;
        v_grade_b      := 0;
        v_grade_c      := 0;
        v_grade_d      := 0;
        v_grade_f      := 0;

        for r_enr in c_enrollments(r_crs.course_id) loop
            if r_enr.score is not null then
                v_graded_count := v_graded_count + 1;
                v_score_sum    := v_score_sum + r_enr.score;
                
                -- CASE inside inner loop for grade distribution
                case fn_letter_grade(r_enr.score)
                    when 'A' then v_grade_a := v_grade_a + 1;
                    when 'B' then v_grade_b := v_grade_b + 1;
                    when 'C' then v_grade_c := v_grade_c + 1;
                    when 'D' then v_grade_d := v_grade_d + 1;
                    else          v_grade_f := v_grade_f + 1;
                end case;
            end if;
        end loop;

        if v_graded_count > 0 then
            v_avg_score := round(v_score_sum / v_graded_count, 1);
        else
            v_avg_score := null;
        end if;

        dbms_output.put_line(
            rpad(r_crs.course_code, 8) ||
            rpad(substr(r_crs.course_name, 1, 26), 28) ||
            rpad(to_char(nvl(v_seats_left, 0)), 7) ||
            rpad(to_char(v_graded_count), 5) ||
            rpad(nvl(to_char(v_avg_score), 'N/A'), 7) ||
            v_grade_a || '/' || v_grade_b || '/' || v_grade_c || '/' || v_grade_d || '/' || v_grade_f
        );

        v_total_courses := v_total_courses + 1;
    end loop;

    dbms_output.put_line('-------------------------------------------------------------------------');
    dbms_output.put_line('Total Courses Reported: ' || v_total_courses);
    dbms_output.put_line('=========================================================================');
exception
    when others then
        raise_application_error(-20015, 'Error generating course report: ' || sqlerrm);
end pr_course_report;
/