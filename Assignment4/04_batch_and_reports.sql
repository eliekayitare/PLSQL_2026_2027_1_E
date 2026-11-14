set serveroutput on
-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student with enough graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1   (minimum graded courses to be processed)
--           p_changed    OUT NUMBER             (GPAs that changed)
--           p_unchanged  OUT NUMBER             (GPAs that stayed the same)
-- Rules   : R7, R8 (through pr_recalculate_gpa), R9
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in  number default 1,
    p_changed    out number,
    p_unchanged  out number
)
is
    cursor c_students is
        select s.student_id,
               (select count(e.score)
                from   enrollments e
                where  e.student_id = s.student_id) as graded_count
        from   students s
        where  s.status = 'Active'
        order by s.student_id;

    v_old students.gpa%type;
    v_new students.gpa%type;
begin
    p_changed   := 0;
    p_unchanged := 0;

    for r in c_students loop
        if r.graded_count >= p_min_graded then
            -- the single-student procedure applies R7 and writes the log row
            pr_recalculate_gpa(r.student_id, v_old, v_new);

            if v_new is not null and (v_old is null or v_new <> v_old) then
                p_changed := p_changed + 1;
            else
                p_unchanged := p_unchanged + 1;
            end if;
        end if;
    end loop;
end pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a performance report per course and a department total
-- Params  : p_department IN courses.department%type DEFAULT NULL (NULL = all departments)
-- Rules   : R3 (seats left through fn_seats_left), R6 (grades through fn_letter_grade)
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
create or replace procedure pr_course_report (
    p_department in courses.department%type default null
)
is
    -- outer cursor: handled manually with OPEN, FETCH and CLOSE
    cursor c_courses is
        select course_id, course_code, course_name, instructor
        from   courses
        where  p_department is null or department = p_department
        order by course_code;

    -- inner cursor with a parameter: the enrollments of one course
    cursor c_enr (p_course_id in enrollments.course_id%type) is
        select score
        from   enrollments
        where  course_id = p_course_id;

    v_course        c_courses%rowtype;
    v_graded        number;
    v_sum           number;
    v_a number; v_b number; v_c number; v_d number; v_f number;

    v_dept_courses  number := 0;
    v_dept_graded   number := 0;
    v_dept_sum      number := 0;
begin
    open c_courses;
    loop
        fetch c_courses into v_course;
        exit when c_courses%notfound;

        v_graded := 0;  v_sum := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

        for r in c_enr(v_course.course_id) loop
            if r.score is not null then
                v_graded := v_graded + 1;
                v_sum    := v_sum + r.score;

                -- grade distribution by R6 (guarded: a CASE statement with no match raises an error)
                case fn_letter_grade(r.score)
                    when 'A' then v_a := v_a + 1;
                    when 'B' then v_b := v_b + 1;
                    when 'C' then v_c := v_c + 1;
                    when 'D' then v_d := v_d + 1;
                    else          v_f := v_f + 1;
                end case;
            end if;
        end loop;

        v_dept_courses := v_dept_courses + 1;
        v_dept_graded  := v_dept_graded + v_graded;
        v_dept_sum     := v_dept_sum + v_sum;

        dbms_output.put_line('Course     : ' || v_course.course_code || ' - ' || v_course.course_name);
        dbms_output.put_line('Instructor : ' || v_course.instructor);
        dbms_output.put_line('Seats left : ' || fn_seats_left(v_course.course_id));
        dbms_output.put_line('Graded     : ' || v_graded || ' | Average: ' ||
            case when v_graded > 0 then to_char(round(v_sum / v_graded, 2)) else 'n/a' end);
        dbms_output.put_line('Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);
        dbms_output.put_line('----------------------------------------');
    end loop;
    close c_courses;

    if v_dept_courses = 0 then
        dbms_output.put_line('No courses found for department: ' || p_department);
    else
        dbms_output.put_line('TOTAL ' || nvl(p_department, 'ALL DEPARTMENTS') ||
            ' | Courses: ' || v_dept_courses || ' | Graded: ' || v_dept_graded ||
            ' | Average: ' ||
            case when v_dept_graded > 0 then to_char(round(v_dept_sum / v_dept_graded, 2)) else 'n/a' end);
    end if;
exception
    when others then
        -- close the cursor if an error happens halfway, then pass the error on
        if c_courses%isopen then
            close c_courses;
        end if;
        raise;
end pr_course_report;
/

set serveroutput on

-- Test 3.1a: default for p_min_graded (the OUT parameters are named to skip the default)
declare
    v_changed   number;
    v_unchanged number;
begin
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    dbms_output.put_line('Default (min 1): changed=' || v_changed || ', unchanged=' || v_unchanged);
    rollback;
end;
/

-- Test 3.1b: named notation with p_min_graded => 3
declare
    v_changed   number;
    v_unchanged number;
begin
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    dbms_output.put_line('Min 3 graded: changed=' || v_changed || ', unchanged=' || v_unchanged);
    rollback;
end;
/

-- Test 3.2: positional, named, and no argument
begin
    pr_course_report('Computer Science');
end;
/
begin
    pr_course_report(p_department => 'English');
end;
/
begin
    pr_course_report;
end;
/

select count(*) as enrollments_now from enrollments;
select count(*) as log_rows_now    from registrar_log;

select count(e.score) as graded, round(avg(e.score), 2) as avg_score
from   enrollments e
join   courses c on c.course_id = e.course_id
where  c.department = 'Computer Science';