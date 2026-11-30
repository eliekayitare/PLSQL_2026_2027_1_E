-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions used by the other packages (R5, R6)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Note    : every function only reads data, so all of them work inside a SELECT
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace package reg_util_pkg
as
    function letter_grade (p_score in number) return varchar2;
    function round_score  (p_score in number) return number;

    function student_name (p_student_id in number) return varchar2;
    function student_name (p_first_name in varchar2,
                           p_last_name  in varchar2) return varchar2;

    function seats_left (p_course_id in number) return number;
    function seats_left (p_course_code in varchar2) return number;

    function format_rwf (p_amount in number) return varchar2;

    -- OVERLOADING: Oracle chooses the version from the call itself: the routine
    -- name plus the number, order and datatypes of the actual arguments.
    -- seats_left(103) passes a NUMBER, so version 1 runs; seats_left('CS202')
    -- passes a VARCHAR2, so version 2 runs. Parameter names, modes and the
    -- return type are not used to choose. Two versions that both take a single
    -- NUMBER would have identical signatures, so Oracle could not tell which one
    -- a call such as seats_left(103) means and would reject the call.
end reg_util_pkg;
/

create or replace package body reg_util_pkg
as
    -- -------------------------------------------
    -- letter_grade
    -- Purpose : converts a score to a letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
    -- Rules   : R6
    -- -------------------------------------------
    function letter_grade (p_score in number) return varchar2
    is
    begin
        return case
            when p_score is null                            then null
            when p_score >= reg_constants_pkg.c_grade_a_min then 'A'
            when p_score >= reg_constants_pkg.c_grade_b_min then 'B'
            when p_score >= reg_constants_pkg.c_grade_c_min then 'C'
            when p_score >= reg_constants_pkg.c_grade_d_min then 'D'
            else 'F'
        end;
    end letter_grade;

    -- -------------------------------------------
    -- round_score
    -- Purpose : rounds a score to the nearest rounding step (0.5)
    -- Params  : p_score IN NUMBER
    -- Returns : NUMBER, or NULL when p_score is NULL
    -- Rules   : R5
    -- -------------------------------------------
    function round_score (p_score in number) return number
    is
    begin
        return round(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    end round_score;

    -- -------------------------------------------
    -- student_name (version 1)
    -- Purpose : first and last name of a student found by ID
    -- Params  : p_student_id IN NUMBER
    -- Returns : VARCHAR2, or 'Unknown student' if the ID does not exist
    -- Rules   : none (helper)
    -- -------------------------------------------
    function student_name (p_student_id in number) return varchar2
    is
        v_name varchar2(101);
    begin
        select first_name || ' ' || last_name
        into   v_name
        from   students
        where  student_id = p_student_id;

        return v_name;
    exception
        when no_data_found then
            return 'Unknown student';
    end student_name;

    -- -------------------------------------------
    -- student_name (version 2)
    -- Purpose : builds the same name from two parts, trimmed and in proper case
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : VARCHAR2
    -- Rules   : none (helper)
    -- -------------------------------------------
    function student_name (p_first_name in varchar2,
                           p_last_name  in varchar2) return varchar2
    is
    begin
        return trim(initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name)));
    end student_name;

    -- -------------------------------------------
    -- seats_left (version 1)
    -- Purpose : seats still free in a course
    -- Params  : p_course_id IN NUMBER
    -- Returns : NUMBER (max_students minus Active enrollments), NULL if no such course
    -- Rules   : R3
    -- -------------------------------------------
    function seats_left (p_course_id in number) return number
    is
        v_max    courses.max_students%type;
        v_active number;
    begin
        select max_students
        into   v_max
        from   courses
        where  course_id = p_course_id;

        select count(*)
        into   v_active
        from   enrollments
        where  course_id = p_course_id
        and    status    = reg_constants_pkg.c_enrollment_active;

        return v_max - v_active;
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- -------------------------------------------
    -- seats_left (version 2)
    -- Purpose : the same figure, found by course code; it calls version 1
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : NUMBER, NULL if no such course code
    -- Rules   : R3
    -- -------------------------------------------
    function seats_left (p_course_code in varchar2) return number
    is
        v_course_id courses.course_id%type;
    begin
        select course_id
        into   v_course_id
        from   courses
        where  course_code = p_course_code;

        -- v_course_id is a NUMBER, so this call resolves to version 1
        return seats_left(v_course_id);
    exception
        when no_data_found then
            return null;
    end seats_left;

    -- -------------------------------------------
    -- format_rwf
    -- Purpose : formats an amount as text with thousands separators
    -- Params  : p_amount IN NUMBER
    -- Returns : VARCHAR2, for example 'RWF 1,500,000'; NULL for a NULL amount
    -- Rules   : none (presentation)
    -- -------------------------------------------
    function format_rwf (p_amount in number) return varchar2
    is
    begin
        if p_amount is null then
            return null;
        end if;
        return 'RWF ' || to_char(round(p_amount), 'FM999,999,999,990');
    end format_rwf;
end reg_util_pkg;
/

select e.enrollment_id,
       reg_util_pkg.student_name(s.student_id)                            as name_by_id,
       reg_util_pkg.student_name(lower(s.first_name), upper(s.last_name)) as name_from_parts,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score + 0.3)                            as score_plus_03_rounded,
       reg_util_pkg.letter_grade(e.score)                                 as grade,
       reg_util_pkg.seats_left(c.course_id)                               as seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                             as seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)                        as course_tuition
from enrollments e
join students s on s.student_id = e.student_id
join courses  c on c.course_id  = e.course_id
where s.student_id in (1001, 1010)
order by e.enrollment_id;

select reg_util_pkg.letter_grade(null)               as null_score,
       reg_util_pkg.letter_grade(89.99)              as below_90,
       reg_util_pkg.letter_grade(90)                 as at_90,
       reg_util_pkg.round_score(87.3)                as r_87_3,
       reg_util_pkg.round_score(87.2)                as r_87_2,
       reg_util_pkg.student_name(9999)               as missing_student,
       reg_util_pkg.student_name('  mary ', ' jOHN') as messy_name,
       reg_util_pkg.seats_left(999)                  as missing_course,
       reg_util_pkg.seats_left('XX999')              as missing_code,
       reg_util_pkg.format_rwf(1500000)              as rwf
from dual;

select object_name, object_type, status
from   user_objects
where  object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
order by object_name, object_type;