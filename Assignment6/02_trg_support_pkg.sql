-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared support for the triggers: error codes, one standard error
--           format, and the maintenance-mode flag (R3, R4, R5, R6, R9, R10, R11, R1)
-- Public  : c_err_invalid_student, c_err_student_not_active, c_err_course_full,
--           c_err_invalid_score, c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode, c_err_gpa_too_low,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : error_text, g_maintenance
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace package trg_support_pkg
as
    c_err_invalid_student    constant pls_integer := -20101;
    c_err_student_not_active constant pls_integer := -20102;
    c_err_course_full        constant pls_integer := -20103;
    c_err_invalid_score      constant pls_integer := -20104;
    c_err_grade_change       constant pls_integer := -20105;
    c_err_course_in_use      constant pls_integer := -20106;
    c_err_capacity_too_low   constant pls_integer := -20107;
    c_err_maintenance_mode   constant pls_integer := -20108;
    c_err_gpa_too_low        constant pls_integer := -20109;

    procedure raise_error (p_code   in pls_integer,
                           p_detail in varchar2 default null);

    procedure set_maintenance_mode (p_on in boolean);

    function is_maintenance_mode return boolean;
end trg_support_pkg;
/

create or replace package body trg_support_pkg
as
    -- private flag: it can only be changed through set_maintenance_mode (R10)
    g_maintenance boolean := false;

    -- -------------------------------------------
    -- error_text (private)
    -- Purpose : standard text for each error code
    -- Params  : p_code IN PLS_INTEGER
    -- Returns : VARCHAR2
    -- -------------------------------------------
    function error_text (p_code in pls_integer) return varchar2
    is
    begin
        return case p_code
            when c_err_invalid_student    then 'Invalid student data'
            when c_err_student_not_active then 'Student is not active'
            when c_err_course_full        then 'Course is full'
            when c_err_invalid_score      then 'Invalid score'
            when c_err_grade_change       then 'Grade cannot be changed on its own'
            when c_err_course_in_use      then 'Course is in use'
            when c_err_capacity_too_low   then 'Capacity is lower than the current enrollments'
            when c_err_maintenance_mode   then 'Maintenance mode is on'
            when c_err_gpa_too_low        then 'GPA is too low for this course'
            else 'Unknown error'
        end;
    end error_text;

    -- -------------------------------------------
    -- raise_error
    -- Purpose : raises the application error for a code with the standard text and a detail
    -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 (default NULL)
    -- Note    : RAISE_APPLICATION_ERROR adds the 'ORA-20103: ' prefix itself,
    --           so the message built here must not contain it
    -- -------------------------------------------
    procedure raise_error (p_code   in pls_integer,
                           p_detail in varchar2 default null)
    is
    begin
        raise_application_error(
            p_code,
            error_text(p_code) || case when p_detail is not null then ': ' || p_detail end);
    end raise_error;

    -- -------------------------------------------
    -- set_maintenance_mode
    -- Purpose : switches maintenance mode on (TRUE) or off (FALSE)
    -- Params  : p_on IN BOOLEAN
    -- Rules   : R10
    -- -------------------------------------------
    procedure set_maintenance_mode (p_on in boolean)
    is
    begin
        g_maintenance := nvl(p_on, false);
    end set_maintenance_mode;

    -- -------------------------------------------
    -- is_maintenance_mode
    -- Purpose : tells the triggers whether maintenance mode is on
    -- Returns : BOOLEAN (so it can only be called from PL/SQL, not from SQL)
    -- Rules   : R10
    -- -------------------------------------------
    function is_maintenance_mode return boolean
    is
    begin
        return g_maintenance;
    end is_maintenance_mode;
end trg_support_pkg;
/

set serveroutput on
begin
    -- test 1: an error with a detail
    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    exception
        when others then
            dbms_output.put_line('Test 1: SQLCODE ' || sqlcode || ' - ' ||
                case when sqlcode = trg_support_pkg.c_err_course_full then 'PASS' else 'FAIL' end);
            dbms_output.put_line('        ' || sqlerrm);
    end;

    -- test 2: a different code, without a detail
    begin
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
    exception
        when others then
            dbms_output.put_line('Test 2: SQLCODE ' || sqlcode || ' - ' ||
                case when sqlcode = trg_support_pkg.c_err_gpa_too_low then 'PASS' else 'FAIL' end);
            dbms_output.put_line('        ' || sqlerrm);
    end;

    -- test 3: the maintenance flag (starts off, can only change through the procedure)
    dbms_output.put_line('Test 3: initially ' ||
        case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
    trg_support_pkg.set_maintenance_mode(true);
    dbms_output.put_line('        after set(true): ' ||
        case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
    trg_support_pkg.set_maintenance_mode(false);
    dbms_output.put_line('        after set(false): ' ||
        case when trg_support_pkg.is_maintenance_mode then 'ON' else 'OFF' end);
end;
/

-- the Assignment 5 helpers the triggers will reuse
select reg_util_pkg.letter_grade(89.99) as below_90,
       reg_util_pkg.letter_grade(90)    as at_90,
       reg_util_pkg.letter_grade(null)  as null_score,
       reg_util_pkg.round_score(87.3)   as r_87_3,
       reg_util_pkg.round_score(87.2)   as r_87_2
from dual;

select object_name, object_type, status
from   user_objects
where  object_name in ('TRG_SUPPORT_PKG', 'REG_UTIL_PKG')
order by object_name, object_type;