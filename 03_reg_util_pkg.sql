-- file: 03_reg_util_pkg.sql
-- phase 2: reg_util_pkg specification and body (insy 8311 - assignment 5)
--
-- package: reg_util_pkg
-- purpose: shared read-only utility functions and overloaded helpers
--          (rules r5, r6, r10; no dml, safe in sql statements)
-- public:  letter_grade, round_score, student_name (2 versions),
--          seats_left (2 versions), format_rwf
-- author:  ONDO ABESSOLO Diamant Anthony | id: 26237

create or replace package reg_util_pkg as
    -- oracle picks the right overload at compile time by matching how many
    -- arguments are passed and their data types. student_name(number) takes a
    -- single student id while student_name(varchar2, varchar2) takes two strings.
    -- seats_left(number) takes a course id while seats_left(varchar2) takes a
    -- course code.
    -- having two overloads that both take a single number parameter would not
    -- work because a call like func(1010) would be ambiguous (pls-00307):
    -- oracle cannot tell whether 1010 means a student id, course id, or another
    -- number value when the parameter list is identical.

    function letter_grade(p_score in number) return varchar2;

    function round_score(p_score in number) return number;

    function student_name(p_student_id in number) return varchar2;

    function student_name(
        p_first_name in varchar2,
        p_last_name  in varchar2
    ) return varchar2;

    function seats_left(p_course_id in number) return number;

    function seats_left(p_course_code in varchar2) return number;

    function format_rwf(p_amount in number) return varchar2;
end reg_util_pkg;
/

create or replace package body reg_util_pkg as

    -- routine: letter_grade
    -- purpose: turns a numeric score into a letter grade, or null if score is null
    -- params:  p_score (in number)
    -- rules:   r6 using constants from reg_constants_pkg
    function letter_grade(p_score in number) return varchar2 is
    begin
        if p_score is null then
            return null;
        end if;

        case
            when p_score >= reg_constants_pkg.c_grade_a_min then
                return 'A';
            when p_score >= reg_constants_pkg.c_grade_b_min then
                return 'B';
            when p_score >= reg_constants_pkg.c_grade_c_min then
                return 'C';
            when p_score >= reg_constants_pkg.c_grade_d_min then
                return 'D';
            else
                return 'F';
        end case;
    end letter_grade;

    -- routine: round_score
    -- purpose: rounds a score to the nearest 0.5 step
    -- params:  p_score (in number)
    -- rules:   r5 using c_score_step
    function round_score(p_score in number) return number is
        v_step number := reg_constants_pkg.c_score_step;
    begin
        if p_score is null then
            return null;
        end if;

        return round(p_score / v_step) * v_step;
    end round_score;

    -- routine: student_name (by student id)
    -- purpose: gets a student's name by id or returns 'Unknown student'
    -- params:  p_student_id (in number)
    -- rules:   read-only lookup, no data changes
    function student_name(p_student_id in number) return varchar2 is
        v_first_name students.first_name%type;
        v_last_name  students.last_name%type;
    begin
        if p_student_id is null then
            return 'Unknown student';
        end if;

        select first_name, last_name
          into v_first_name, v_last_name
          from students
         where student_id = p_student_id;

        return student_name(v_first_name, v_last_name);
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- routine: student_name (by first and last name)
    -- purpose: trims and formats first and last name in proper case
    -- params:  p_first_name (in varchar2), p_last_name (in varchar2)
    -- rules:   read-only string formatting
    function student_name(
        p_first_name in varchar2,
        p_last_name  in varchar2
    ) return varchar2 is
        v_full_name varchar2(120);
    begin
        v_full_name := trim(
            initcap(nvl(trim(p_first_name), '')) || ' ' ||
            initcap(nvl(trim(p_last_name), ''))
        );

        if v_full_name is null then
            return 'Unknown student';
        end if;

        return v_full_name;
    end student_name;

    -- routine: seats_left (by course id)
    -- purpose: returns remaining active seats for a course, or null if not found
    -- params:  p_course_id (in number)
    -- rules:   r3 and c_status_active
    function seats_left(p_course_id in number) return number is
        v_max_students number;
        v_active_cnt   number := 0;
    begin
        if p_course_id is null then
            return null;
        end if;

        select max_students
          into v_max_students
          from courses
         where course_id = p_course_id;

        select count(*)
          into v_active_cnt
          from enrollments
         where course_id = p_course_id
           and status = reg_constants_pkg.c_status_active;

        return nvl(v_max_students, 0) - v_active_cnt;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- routine: seats_left (by course code)
    -- purpose: finds course_id for course_code and reuses seats_left(number)
    -- params:  p_course_code (in varchar2)
    -- rules:   r3 without repeating calculation logic
    function seats_left(p_course_code in varchar2) return number is
        v_course_id courses.course_id%type;
    begin
        if p_course_code is null then
            return null;
        end if;

        select course_id
          into v_course_id
          from courses
         where upper(trim(course_code)) = upper(trim(p_course_code));

        return seats_left(v_course_id);
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- routine: format_rwf
    -- purpose: formats a number as 'RWF 1,500,000'
    -- params:  p_amount (in number)
    -- rules:   r10 display formatting
    function format_rwf(p_amount in number) return varchar2 is
        v_clean_amt number;
    begin
        if p_amount is null then
            return null;
        end if;

        v_clean_amt := round(p_amount);

        if v_clean_amt = 0 then
            return 'RWF 0';
        end if;

        return 'RWF ' || trim(to_char(v_clean_amt, 'FM999,999,999,990'));
    end format_rwf;

end reg_util_pkg;
/

-- proof query calling every public function on real rows inside a select
select
    e.enrollment_id,
    reg_util_pkg.student_name(e.student_id)                         as student_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name)            as student_by_parts,
    c.course_code,
    e.score                                                         as raw_score,
    reg_util_pkg.round_score(e.score)                               as rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score))    as calc_grade,
    reg_util_pkg.seats_left(c.course_id)                            as seats_by_id,
    reg_util_pkg.seats_left(c.course_code)                          as seats_by_code,
    reg_util_pkg.format_rwf(nvl(c.credits, 0) * 150000)             as course_tuition_fmt
from
    enrollments e
join
    students s on e.student_id = s.student_id
join
    courses c on e.course_id = c.course_id
where
    rownum <= 10
order by
    e.enrollment_id;