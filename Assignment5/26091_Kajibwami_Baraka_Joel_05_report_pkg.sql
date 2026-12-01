set serveroutput on;


-- ===========================================
-- package: report_pkg
-- purpose: student reports and tuition
-- public: tuition_for_student, tuition_for_credits, student_transcript, course_report
-- ===========================================

create or replace package report_pkg as

    function tuition_for_student(
        p_student_id number
    ) return number;

    function tuition_for_credits(
        p_credits number
    ) return number;

    procedure student_transcript(
        p_student_id in number
    );

    procedure course_report(
        p_department in varchar2 default null
    );

end report_pkg;
/

-- implementation of the tuition functions

create or replace package body report_pkg as

    -- calculates tuition from total credits
    function tuition_for_credits(
        p_credits number
    ) return number
    is
    begin
        return nvl(p_credits, 0) *
            reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- calculates tuition for one student
    function tuition_for_student(
        p_student_id number
    ) return number
    is
        v_credits number;
    begin

        select nvl(sum(c.credits), 0)
        into v_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
        and e.status = reg_constants_pkg.c_active_status;

        return tuition_for_credits(v_credits);

    end tuition_for_student;


    -- remaining procedures are implemented below

end report_pkg;
/


-- create a student transcript 
create or replace procedure student_transcript(
    p_student_id in number
)
is
    v_student_name varchar2(250);
    v_gpa number;
    v_total_credits number := 0;

begin

    select
        reg_util_pkg.student_name(p_student_id),
        gpa
    into
        v_student_name,
        v_gpa
    from students
    where student_id = p_student_id;

    dbms_output.put_line('================================');
    dbms_output.put_line('student transcript');
    dbms_output.put_line('================================');

    dbms_output.put_line('student: ' || v_student_name);
    dbms_output.put_line('student id: ' || p_student_id);

    for r in (
        select
            c.course_code,
            c.course_name,
            c.credits,
            e.score,
            e.grade
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
          and e.status = reg_constants_pkg.c_active_status
        order by c.course_code
    )
    loop

        v_total_credits := v_total_credits + r.credits;

        dbms_output.put_line('--------------------------------');
        dbms_output.put_line('course code: ' || r.course_code);
        dbms_output.put_line('course name: ' || r.course_name);
        dbms_output.put_line('credits: ' || r.credits);

        if r.score is null then
            dbms_output.put_line('score: not graded');
        else
            dbms_output.put_line('score: ' || r.score);
        end if;

        dbms_output.put_line(
            'grade: ' || nvl(r.grade, 'not graded')
        );

    end loop;

    dbms_output.put_line('--------------------------------');
    dbms_output.put_line('gpa: ' || nvl(v_gpa, 0));
    dbms_output.put_line('total credits: ' || v_total_credits);

    dbms_output.put_line(
        'tuition: ' ||
        reg_util_pkg.format_rwf(
            tuition_for_credits(v_total_credits)
        )
    );

    dbms_output.put_line('================================');

exception
    when no_data_found then
        dbms_output.put_line(
            'error: student id ' || p_student_id || ' does not exist.'
        );

    when too_many_rows then
        dbms_output.put_line(
            'error: multiple student records found.'
        );

    when others then
        dbms_output.put_line('error: ' || sqlerrm);
        raise;

end student_transcript;
/

  



-- course report
create or replace procedure course_report(
    p_department in varchar2 default null
)
is
    cursor course_cursor is
        select
            course_id,
            course_code,
            course_name,
            department
        from courses
        where p_department is null
           or upper(department) = upper(p_department)
        order by course_code;

    cursor enrollment_cursor(
        p_course_id number
    ) is
        select score
        from enrollments
        where course_id = p_course_id
          and status = reg_constants_pkg.c_active_status;

    v_course courses%rowtype;
    v_score number;

    v_a number := 0;
    v_b number := 0;
    v_c number := 0;
    v_d number := 0;
    v_f number := 0;
    v_ungraded number := 0;

begin
    open course_cursor;

    loop
        fetch course_cursor into
            v_course.course_id,
            v_course.course_code,
            v_course.course_name,
            v_course.department;

        exit when course_cursor%notfound;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;
        v_ungraded := 0;

        dbms_output.put_line('================================');
        dbms_output.put_line('course: ' || v_course.course_code);
        dbms_output.put_line('name: ' || v_course.course_name);
        dbms_output.put_line('department: ' || v_course.department);

        dbms_output.put_line(
            'seats left: ' ||
            reg_util_pkg.seats_left(v_course.course_id)
        );

        open enrollment_cursor(v_course.course_id);

        loop
            fetch enrollment_cursor into v_score;

            exit when enrollment_cursor%notfound;

            if v_score is null then
                v_ungraded := v_ungraded + 1;
            else
                case reg_util_pkg.letter_grade(v_score)
                    when 'A' then
                        v_a := v_a + 1;

                    when 'B' then
                        v_b := v_b + 1;

                    when 'C' then
                        v_c := v_c + 1;

                    when 'D' then
                        v_d := v_d + 1;

                    when 'F' then
                        v_f := v_f + 1;

                    else
                        null;
                end case;
            end if;

        end loop;

        close enrollment_cursor;

        dbms_output.put_line('grade A: ' || v_a);
        dbms_output.put_line('grade B: ' || v_b);
        dbms_output.put_line('grade C: ' || v_c);
        dbms_output.put_line('grade D: ' || v_d);
        dbms_output.put_line('grade F: ' || v_f);
        dbms_output.put_line('ungraded: ' || v_ungraded);

    end loop;

    close course_cursor;

exception
    when others then
        if enrollment_cursor%isopen then
            close enrollment_cursor;
        end if;

        if course_cursor%isopen then
            close course_cursor;
        end if;

        dbms_output.put_line('error: ' || sqlerrm);
        raise;

end course_report;
/




