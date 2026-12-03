-- ============================================
-- Phase 4.1: Tuition Functions
-- Package: REPORT_PKG
-- Purpose: Defines public tuition calculation functions
-- ============================================

create or replace package report_pkg as

    -- Calculates tuition for a student's Active enrollments
    function tuition_for_student(
        p_student_id in number
    ) return number;

    -- Calculates tuition based on the total number of credits
    function tuition_for_credits(
        p_credits in number
    ) return number;

end report_pkg;
/


-- ============================================
-- Phase 4.1: Tuition Functions
-- Package: REPORT_PKG
-- Purpose: Implements tuition calculation functions
-- ============================================

create or replace package body report_pkg as

    -- Calculates tuition using the cost per credit
    function tuition_for_credits(
        p_credits in number
    ) return number is
    begin
        return p_credits * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- Calculates tuition for a student's Active enrollments
    function tuition_for_student(
        p_student_id in number
    ) return number is
        v_total_credits number;
    begin
        -- Gets the total credits from Active enrollments
        select nvl(sum(c.credits), 0)
        into v_total_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
        and e.status = reg_constants_pkg.c_enrollment_active_status;

        -- Uses the tuition function to calculate the final amount
        return tuition_for_credits(v_total_credits);
    end tuition_for_student;

end report_pkg;
/

-- ============================================
-- Phase 4: Reporting Package
-- Package: REPORT_PKG
-- 4.2  student_transcript
-- Purpose: Provides student tuition and academic reports
-- ============================================

create or replace package report_pkg as

    -- Phase 4.1: Tuition functions
    function tuition_for_student(
        p_student_id in number
    ) return number;

    function tuition_for_credits(
        p_credits in number
    ) return number;

    -- Phase 4.2: Student transcript
    procedure student_transcript(
        p_student_id in number
    );

end report_pkg;
/


-- ============================================
-- Phase 4: Reporting Package
-- Package: REPORT_PKG
--  4.2 : student_transcript
-- Purpose: Implements tuition functions and student transcript
-- ============================================

create or replace package body report_pkg as

    -- Phase 4.1: Calculates tuition using the cost per credit
    function tuition_for_credits(
        p_credits in number
    ) return number is
    begin
        return p_credits * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- Phase 4.1: Calculates tuition for a student's Active enrollments
    function tuition_for_student(
        p_student_id in number
    ) return number is
        v_total_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_total_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
        and e.status = reg_constants_pkg.c_enrollment_active_status;

        return tuition_for_credits(v_total_credits);
    end tuition_for_student;


    -- Phase 4.2: Displays a student's academic transcript
    procedure student_transcript(
        p_student_id in number
    ) is
        v_gpa number;
        v_total_credits number;
    begin
        -- Gets the student's GPA
        select gpa
        into v_gpa
        from students
        where student_id = p_student_id;

        dbms_output.put_line('========================================');
        dbms_output.put_line('           STUDENT TRANSCRIPT');
        dbms_output.put_line('========================================');
        dbms_output.put_line('Student ID: ' || p_student_id);

        -- Displays the student's courses using a cursor FOR loop
        for r in (
            select c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            from enrollments e
            join courses c
                on e.course_id = c.course_id
            where e.student_id = p_student_id
            order by c.course_code
        ) loop

            dbms_output.put_line(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                nvl(to_char(r.score), 'Not graded') ||
                ' | Grade: ' ||
                nvl(r.grade, 'Not graded')
            );

        end loop;

        -- Calculates the total credits from the student's enrollments
        select nvl(sum(c.credits), 0)
        into v_total_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id;

        -- Displays GPA, total credits and formatted tuition
        dbms_output.put_line('----------------------------------------');
        dbms_output.put_line('GPA: ' || nvl(to_char(v_gpa), '0'));
        dbms_output.put_line('Total Credits: ' || v_total_credits);
        dbms_output.put_line(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
        dbms_output.put_line('========================================');

    end student_transcript;

end report_pkg;
/





-- ============================================
-- Phase 4: Reporting Package
-- Package: REPORT_PKG
-- Purpose: Implements tuition and academic reports
-- ============================================

create or replace package report_pkg as

function tuition_for_student(
p_student_id in number
) return number;

function tuition_for_credits(
p_credits in number
) return number;

procedure student_transcript(
p_student_id in number
);

procedure course_report(
p_department in varchar2 default null
);

end report_pkg;
/

-- ============================================
-- Phase 4: Reporting Package
-- Package: REPORT_PKG
-- Purpose: Implements tuition and academic reports
-- ============================================

create or replace package body report_pkg as

    -- Phase 4.1: Calculates tuition using the cost per credit
    function tuition_for_credits(
        p_credits in number
    ) return number is
    begin
        return p_credits * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- Phase 4.1: Calculates tuition for a student's Active enrollments
    function tuition_for_student(
        p_student_id in number
    ) return number is
        v_total_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_total_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
        and e.status = reg_constants_pkg.c_enrollment_active_status;

        return tuition_for_credits(v_total_credits);
    end tuition_for_student;


    -- Phase 4.2: Displays a student's academic transcript
    procedure student_transcript(
        p_student_id in number
    ) is
        v_gpa number;
        v_total_credits number;
    begin
        select gpa
        into v_gpa
        from students
        where student_id = p_student_id;

        dbms_output.put_line('========================================');
        dbms_output.put_line('           STUDENT TRANSCRIPT');
        dbms_output.put_line('========================================');
        dbms_output.put_line('Student ID: ' || p_student_id);

        for r in (
            select c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            from enrollments e
            join courses c
                on e.course_id = c.course_id
            where e.student_id = p_student_id
            order by c.course_code
        ) loop

            dbms_output.put_line(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                nvl(to_char(r.score), 'Not graded') ||
                ' | Grade: ' ||
                nvl(r.grade, 'Not graded')
            );

        end loop;

        select nvl(sum(c.credits), 0)
        into v_total_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id;

        dbms_output.put_line('----------------------------------------');
        dbms_output.put_line('GPA: ' || nvl(to_char(v_gpa), '0'));
        dbms_output.put_line('Total Credits: ' || v_total_credits);
        dbms_output.put_line(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
        dbms_output.put_line('========================================');

    end student_transcript;


    -- Phase 4.3: Generates a report for courses by department
    procedure course_report(
        p_department in varchar2 default null
    ) is

        cursor c_courses is
            select course_id, course_code, course_name
            from courses
            where p_department is null
               or department = p_department
            order by course_code;

        cursor c_enrollments(p_course_id number) is
            select score
            from enrollments
            where course_id = p_course_id
            and status = reg_constants_pkg.c_enrollment_active_status;

        v_course c_courses%rowtype;
        v_grade varchar2(2);
        v_seats_left number;

        v_a number;
        v_b number;
        v_c number;
        v_d number;
        v_f number;

        v_course_count number := 0;

    begin
        dbms_output.put_line('========================================');
        dbms_output.put_line('             COURSE REPORT');
        dbms_output.put_line('========================================');

        if p_department is null then
            dbms_output.put_line('Department: All Departments');
        else
            dbms_output.put_line('Department: ' || p_department);
        end if;

        open c_courses;

        loop
            fetch c_courses into v_course;
            exit when c_courses%notfound;

            v_course_count := v_course_count + 1;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            v_seats_left := reg_util_pkg.seats_left(v_course.course_id);

            -- Processes enrollments for the current course
            for r in c_enrollments(v_course.course_id) loop

                if r.score is not null then
                    v_grade := reg_util_pkg.letter_grade(r.score);

                    case v_grade
                        when 'A' then v_a := v_a + 1;
                        when 'B' then v_b := v_b + 1;
                        when 'C' then v_c := v_c + 1;
                        when 'D' then v_d := v_d + 1;
                        when 'F' then v_f := v_f + 1;
                    end case;
                end if;

            end loop;

            dbms_output.put_line('----------------------------------------');
            dbms_output.put_line('Course: ' || v_course.course_code);
            dbms_output.put_line('Name: ' || v_course.course_name);
            dbms_output.put_line('Seats Left: ' || v_seats_left);
            dbms_output.put_line('Grade Distribution:');
            dbms_output.put_line('A: ' || v_a);
            dbms_output.put_line('B: ' || v_b);
            dbms_output.put_line('C: ' || v_c);
            dbms_output.put_line('D: ' || v_d);
            dbms_output.put_line('F: ' || v_f);

        end loop;

        close c_courses;

        if v_course_count = 0 then
            dbms_output.put_line('No courses found for this department.');
        end if;

        dbms_output.put_line('========================================');

    exception
        when others then
            if c_courses%isopen then
                close c_courses;
            end if;
            raise;

    end course_report;

end report_pkg;
/

--Test using computer science by envoking course report from package
set serveroutput on;
begin
    report_pkg.course_report('Computer Science');
end;
/

--Test using baseline for comparing whether results match
-- Phase 0: Baseline grade distribution for Computer Science

select
    c.course_code,
    c.course_name,
    sum(case when e.score is not null and reg_util_pkg.letter_grade(e.score) = 'A' then 1 else 0 end) as grade_a,
    sum(case when e.score is not null and reg_util_pkg.letter_grade(e.score) = 'B' then 1 else 0 end) as grade_b,
    sum(case when e.score is not null and reg_util_pkg.letter_grade(e.score) = 'C' then 1 else 0 end) as grade_c,
    sum(case when e.score is not null and reg_util_pkg.letter_grade(e.score) = 'D' then 1 else 0 end) as grade_d,
    sum(case when e.score is not null and reg_util_pkg.letter_grade(e.score) = 'F' then 1 else 0 end) as grade_f
from courses c
left join enrollments e
    on c.course_id = e.course_id
    and e.status = 'Active'
where c.department = 'Computer Science'
group by c.course_code, c.course_name
order by c.course_code;



