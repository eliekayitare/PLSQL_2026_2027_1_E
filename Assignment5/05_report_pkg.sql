-- file: 05_report_pkg.sql
-- phase 4: report_pkg specification and body (INSY 8311 - assignment 5)
--
-- package: report_pkg
-- purpose: tuition calculations, student transcripts, and department course reports
--          (rule r10; uses cursors, loops, reg_constants_pkg, and reg_util_pkg)
-- public:  tuition_for_credits, tuition_for_student,
--          student_transcript, course_report
-- author:  ONDO ABESSOLO Diamant Anthony | id: 26237

create or replace package report_pkg as
    function tuition_for_credits(p_credits in number) return number;

    function tuition_for_student(p_student_id in number) return number;

    procedure student_transcript(p_student_id in number);

    procedure course_report(p_department in varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg as

    -- routine: tuition_for_credits
    -- purpose: multiplies credit hours by the tuition rate constant
    -- params:  p_credits (in number)
    -- rules:   r10 using reg_constants_pkg.c_tuition_per_credit
    function tuition_for_credits(p_credits in number) return number is
    begin
        return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    -- routine: tuition_for_student
    -- purpose: sums active credits for a student and delegates to tuition_for_credits
    -- params:  p_student_id (in number)
    -- rules:   r10, c_status_active; returns 0 if student has no active enrollments
    function tuition_for_student(p_student_id in number) return number is
        v_total_credits number := 0;
    begin
        if p_student_id is null then
            return 0;
        end if;

        select nvl(sum(c.credits), 0)
          into v_total_credits
          from enrollments e
          join courses c on e.course_id = c.course_id
         where e.student_id = p_student_id
           and e.status = reg_constants_pkg.c_status_active;

        return tuition_for_credits(v_total_credits);
    end tuition_for_student;

    -- routine: student_transcript
    -- purpose: prints each enrolled course and summary totals (gpa, credits, tuition)
    -- params:  p_student_id (in number)
    -- rules:   cursor for loop over enrollments; r6, r7, r10
    procedure student_transcript(p_student_id in number) is
        v_stu_name      varchar2(150);
        v_gpa           students.gpa%type;
        v_status        students.status%type;
        v_total_credits number := 0;
        v_row_count     pls_integer := 0;
        v_score_text    varchar2(30);
        v_grade_text    varchar2(15);

        cursor cur_transcript is
            select c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status as enrollment_status
              from enrollments e
              join courses c on e.course_id = c.course_id
             where e.student_id = p_student_id
             order by c.course_code;
    begin
        begin
            select gpa, status
              into v_gpa, v_status
              from students
             where student_id = p_student_id;
        exception
            when no_data_found then
                dbms_output.put_line('Student ' || nvl(to_char(p_student_id), 'NULL') || ' not found.');
                return;
        end;

        v_stu_name := reg_util_pkg.student_name(p_student_id);

        dbms_output.put_line('========================================================================');
        dbms_output.put_line('TRANSCRIPT: ' || v_stu_name || ' (ID: ' || p_student_id || ', Status: ' || v_status || ')');
        dbms_output.put_line('------------------------------------------------------------------------');

        for rec in cur_transcript loop
            v_row_count := v_row_count + 1;

            if rec.score is null then
                v_score_text := 'Not graded';
                v_grade_text := '-';
            else
                v_score_text := to_char(rec.score, 'FM990.0');
                v_grade_text := nvl(reg_util_pkg.letter_grade(rec.score), '-');
            end if;

            if rec.enrollment_status = reg_constants_pkg.c_status_active then
                v_total_credits := v_total_credits + nvl(rec.credits, 0);
            end if;

            dbms_output.put_line(
                rpad(rec.course_code, 8) || ' | ' ||
                rpad(substr(rec.course_name, 1, 30), 30) || ' | ' ||
                'Credits: ' || rec.credits || ' | ' ||
                'Score: ' || rpad(v_score_text, 10) || ' | ' ||
                'Grade: ' || v_grade_text
            );
        end loop;

        if v_row_count = 0 then
            dbms_output.put_line('No enrollments recorded.');
        end if;

        dbms_output.put_line('------------------------------------------------------------------------');
        dbms_output.put_line(
            'GPA: ' || nvl(to_char(v_gpa, 'FM990.00'), 'N/A') ||
            ' | Active Credits: ' || v_total_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
        dbms_output.put_line('========================================================================');
    end student_transcript;

    -- routine: course_report
    -- purpose: prints seats left and grade breakdown per course for a department
    --          (or all departments when p_department is null)
    -- params:  p_department (in varchar2 default null)
    -- rules:   explicit outer cursor (open/fetch/close) + parameterized inner cursor;
    --          uses reg_util_pkg.seats_left and reg_util_pkg.letter_grade
    procedure course_report(p_department in varchar2 default null) is
        cursor cur_courses is
            select course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
              from courses
             where p_department is null
                or upper(trim(department)) = upper(trim(p_department))
             order by course_code;

        cursor cur_enrollments(cp_course_id in number) is
            select score
              from enrollments
             where course_id = cp_course_id;

        v_course_rec   cur_courses%rowtype;
        v_grade        varchar2(2);
        v_cnt_a        pls_integer;
        v_cnt_b        pls_integer;
        v_cnt_c        pls_integer;
        v_cnt_d        pls_integer;
        v_cnt_f        pls_integer;
        v_cnt_ungraded pls_integer;
        v_courses_seen pls_integer := 0;
    begin
        dbms_output.put_line('========================================================================');
        dbms_output.put_line('COURSE REPORT - Department: ' || nvl(p_department, 'ALL DEPARTMENTS'));
        dbms_output.put_line('========================================================================');

        open cur_courses;
        loop
            fetch cur_courses into v_course_rec;
            exit when cur_courses%notfound;

            v_courses_seen := v_courses_seen + 1;
            v_cnt_a        := 0;
            v_cnt_b        := 0;
            v_cnt_c        := 0;
            v_cnt_d        := 0;
            v_cnt_f        := 0;
            v_cnt_ungraded := 0;

            for enr in cur_enrollments(v_course_rec.course_id) loop
                if enr.score is null then
                    v_cnt_ungraded := v_cnt_ungraded + 1;
                else
                    v_grade := reg_util_pkg.letter_grade(enr.score);
                    case v_grade
                        when 'A' then v_cnt_a := v_cnt_a + 1;
                        when 'B' then v_cnt_b := v_cnt_b + 1;
                        when 'C' then v_cnt_c := v_cnt_c + 1;
                        when 'D' then v_cnt_d := v_cnt_d + 1;
                        when 'F' then v_cnt_f := v_cnt_f + 1;
                        else null;
                    end case;
                end if;
            end loop;

            dbms_output.put_line(
                rpad(v_course_rec.course_code, 8) || ' | ' ||
                rpad(substr(v_course_rec.course_name, 1, 30), 30) || ' | ' ||
                'Seats left: ' || nvl(to_char(reg_util_pkg.seats_left(v_course_rec.course_id)), 'N/A') || ' | ' ||
                'A:' || v_cnt_a ||
                ' B:' || v_cnt_b ||
                ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d ||
                ' F:' || v_cnt_f ||
                ' Ungraded:' || v_cnt_ungraded
            );
        end loop;
        close cur_courses;

        if v_courses_seen = 0 then
            dbms_output.put_line('No courses found for department: ' || nvl(p_department, 'ALL'));
        end if;
        dbms_output.put_line('========================================================================');
    end course_report;

end report_pkg;
/

-- verification queries & procedure calls comparing against phase 0 baseline
set serveroutput on;

-- 4.1 verify tuition_for_student in select for students 1001 to 1010
select
    s.student_id,
    reg_util_pkg.student_name(s.student_id)                       as full_name,
    report_pkg.tuition_for_student(s.student_id)                  as tuition_rwf,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) as tuition_formatted
from
    students s
where
    s.student_id between 1001 and 1010
order by
    s.student_id;

-- 4.2 sample transcript output
begin
    report_pkg.student_transcript(1001);
end;
/

-- 4.3 computer science course report (compare grade counts with phase 0 query 2)
begin
    report_pkg.course_report('Computer Science');
end;
/