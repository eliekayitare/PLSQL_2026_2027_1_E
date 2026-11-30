-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course performance report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report (department DEFAULT NULL)
-- Private : none (all four routines are called from outside)
-- Note    : the two functions only read data, so they work inside a SELECT
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace package report_pkg
as
    function tuition_for_credits (p_credits    in number) return number;
    function tuition_for_student (p_student_id in number) return number;

    procedure student_transcript (p_student_id in number);

    procedure course_report (p_department in varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg
as
    -- -------------------------------------------
    -- tuition_for_credits
    -- Purpose : applies the tuition rate constant to a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : NUMBER (RWF); 0 for a NULL credit count
    -- Rules   : R10
    -- -------------------------------------------
    function tuition_for_credits (p_credits in number) return number
    is
    begin
        return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    -- -------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition over the student's Active enrollments; it calls tuition_for_credits
    -- Params  : p_student_id IN NUMBER
    -- Returns : NUMBER (RWF); 0 when the student has no Active enrollment
    -- Rules   : R10
    -- -------------------------------------------
    function tuition_for_student (p_student_id in number) return number
    is
        v_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into   v_credits
        from   enrollments e
        join   courses c on c.course_id = e.course_id
        where  e.student_id = p_student_id
        and    e.status     = reg_constants_pkg.c_enrollment_active;

        return tuition_for_credits(v_credits);
    end tuition_for_student;

    -- -------------------------------------------
    -- student_transcript
    -- Purpose : prints one line per enrollment, then GPA, total credits and tuition
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6 (grade shown through reg_util_pkg.letter_grade), R10
    -- -------------------------------------------
    procedure student_transcript (p_student_id in number)
    is
        cursor c_transcript (p_id in enrollments.student_id%type) is
            select c.course_code, c.course_name, c.credits, e.score, e.status
            from   enrollments e
            join   courses c on c.course_id = e.course_id
            where  e.student_id = p_id
            order by c.course_code;

        v_gpa           students.gpa%type;
        v_total_credits number := 0;
        v_lines         number := 0;
    begin
        begin
            select gpa
            into   v_gpa
            from   students
            where  student_id = p_student_id;
        exception
            when no_data_found then
                dbms_output.put_line('Transcript: student ' || p_student_id || ' not found');
                return;
        end;

        dbms_output.put_line('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');

        for r in c_transcript(p_student_id) loop
            v_lines := v_lines + 1;

            -- only Active enrollments count towards credits and tuition (R10)
            if r.status = reg_constants_pkg.c_enrollment_active then
                v_total_credits := v_total_credits + r.credits;
            end if;

            dbms_output.put_line(r.course_code || ' | ' || r.course_name || ' | ' || r.credits || ' cr | ' ||
                case when r.score is null then 'Not graded' else to_char(r.score, 'FM990.0') end ||
                ' | ' || nvl(reg_util_pkg.letter_grade(r.score), '-'));
        end loop;

        if v_lines = 0 then
            dbms_output.put_line('No enrollments');
        end if;

        dbms_output.put_line('GPA: ' || nvl(to_char(v_gpa, 'FM0.00'), 'n/a'));
        dbms_output.put_line('Total credits: ' || v_total_credits);
        dbms_output.put_line('Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    end student_transcript;

    -- -------------------------------------------
    -- course_report
    -- Purpose : performance report per course and a department total
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
    -- Rules   : R3 (seats through reg_util_pkg.seats_left), R6 (reg_util_pkg.letter_grade)
    -- -------------------------------------------
    procedure course_report (p_department in varchar2 default null)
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

        v_course   c_courses%rowtype;
        v_enrolled number;
        v_graded   number;
        v_sum      number;
        v_a number; v_b number; v_c number; v_d number; v_f number;

        t_courses  number := 0;
        t_graded   number := 0;
        t_ungraded number := 0;
        t_sum      number := 0;
        t_a number := 0; t_b number := 0; t_c number := 0; t_d number := 0; t_f number := 0;
    begin
        open c_courses;
        loop
            fetch c_courses into v_course;
            exit when c_courses%notfound;

            v_enrolled := 0;  v_graded := 0;  v_sum := 0;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

            for r in c_enr(v_course.course_id) loop
                v_enrolled := v_enrolled + 1;

                if r.score is not null then
                    v_graded := v_graded + 1;
                    v_sum    := v_sum + r.score;

                    -- grade distribution from the score, by rule R6
                    case reg_util_pkg.letter_grade(r.score)
                        when 'A' then v_a := v_a + 1;
                        when 'B' then v_b := v_b + 1;
                        when 'C' then v_c := v_c + 1;
                        when 'D' then v_d := v_d + 1;
                        else          v_f := v_f + 1;
                    end case;
                end if;
            end loop;

            t_courses  := t_courses + 1;
            t_graded   := t_graded + v_graded;
            t_ungraded := t_ungraded + (v_enrolled - v_graded);
            t_sum      := t_sum + v_sum;
            t_a := t_a + v_a;  t_b := t_b + v_b;  t_c := t_c + v_c;
            t_d := t_d + v_d;  t_f := t_f + v_f;

            dbms_output.put_line('Course     : ' || v_course.course_code || ' - ' || v_course.course_name);
            dbms_output.put_line('Instructor : ' || v_course.instructor);
            dbms_output.put_line('Seats left : ' || reg_util_pkg.seats_left(v_course.course_id));
            dbms_output.put_line('Enrolled   : ' || v_enrolled || ' | Graded: ' || v_graded ||
                ' | Ungraded: ' || (v_enrolled - v_graded) || ' | Average: ' ||
                case when v_graded > 0 then to_char(round(v_sum / v_graded, 2), 'FM990.00') else 'n/a' end);
            dbms_output.put_line('Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);
            dbms_output.put_line('----------------------------------------');
        end loop;
        close c_courses;

        if t_courses = 0 then
            dbms_output.put_line('No courses found for department: ' || p_department);
        else
            dbms_output.put_line('TOTAL ' || nvl(p_department, 'ALL DEPARTMENTS') ||
                ' | Courses: ' || t_courses || ' | Graded: ' || t_graded || ' | Ungraded: ' || t_ungraded ||
                ' | Average: ' ||
                case when t_graded > 0 then to_char(round(t_sum / t_graded, 2), 'FM990.00') else 'n/a' end);
            dbms_output.put_line('TOTAL Grades: A=' || t_a || ' B=' || t_b || ' C=' || t_c || ' D=' || t_d || ' F=' || t_f);
        end if;
    exception
        when others then
            -- close the cursor if an error happens halfway, then pass the error on
            if c_courses%isopen then
                close c_courses;
            end if;
            raise;
    end course_report;
end report_pkg;
/

select s.student_id,
       reg_util_pkg.student_name(s.student_id)                                 as student_name,
       report_pkg.tuition_for_student(s.student_id)                            as tuition_rwf,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id))   as tuition_text
from   students s
where  s.student_id between 1001 and 1010
order by s.student_id;

select report_pkg.tuition_for_credits(4) as four_credits from dual;

set serveroutput on
exec report_pkg.student_transcript(1001)
exec report_pkg.student_transcript(1010)
exec report_pkg.student_transcript(9999)

exec report_pkg.course_report('Computer Science')
exec report_pkg.course_report(p_department => 'English')
exec report_pkg.course_report

select object_name, object_type, status
from   user_objects
where  object_name like '%PKG'
order by object_name, object_type;
