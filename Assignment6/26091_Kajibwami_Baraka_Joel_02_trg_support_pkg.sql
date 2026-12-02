set serveroutput on;
-- =========================================
-- Phase 1: Trigger support package
-- Task 1.1: Create the package specification
-- ==========================================

-- Implementation code

create or replace package trg_support_pkg as

    c_err_invalid_student constant pls_integer := -20101;
    c_err_student_not_active constant pls_integer := -20102;
    c_err_course_full constant pls_integer := -20103;
    c_err_invalid_score constant pls_integer := -20104;
    c_err_grade_change constant pls_integer := -20105;
    c_err_course_in_use constant pls_integer := -20106;
    c_err_capacity_too_low constant pls_integer := -20107;
    c_err_maintenance_mode constant pls_integer := -20108;
    c_err_gpa_too_low constant pls_integer := -20109;

    procedure raise_error(
        p_code in pls_integer,
        p_detail in varchar2 default null
    );

    procedure set_maintenance_mode(
        p_on in boolean
    );

    function is_maintenance_mode
    return boolean;

end trg_support_pkg;
/


-- Task 1.2: Create the package body
-- Implementatio code


create or replace package body trg_support_pkg as

    g_maintenance_mode boolean := false;

    function error_message(
        p_code in pls_integer
    ) return varchar2 is
    begin
        case p_code
            when c_err_invalid_student then
                return 'Invalid student information';

            when c_err_student_not_active then
                return 'Student is not active';

            when c_err_course_full then
                return 'Course is full';

            when c_err_invalid_score then
                return 'Invalid score. Score must be between 0 and 100';

            when c_err_grade_change then
                return 'Grade cannot be changed without changing score';

            when c_err_course_in_use then
                return 'Course cannot be deleted because it has enrollments';

            when c_err_capacity_too_low then
                return 'Course capacity is below active enrollments';

            when c_err_maintenance_mode then
                return 'Enrollment changes are disabled during maintenance';

            when c_err_gpa_too_low then
                return 'GPA must be at least 3.0 for 500-level courses';

            else
                return 'Unknown database error';
        end case;
    end error_message;


    procedure raise_error(
        p_code in pls_integer,
        p_detail in varchar2 default null
    ) is
        v_message varchar2(2000);
    begin
        v_message := error_message(p_code);

        if p_detail is not null then
            v_message := v_message || ': ' || p_detail;
        end if;

        raise_application_error(p_code, v_message);
    end raise_error;


    procedure set_maintenance_mode(
        p_on in boolean
    ) is
    begin
        g_maintenance_mode := p_on;
    end set_maintenance_mode;


    function is_maintenance_mode
    return boolean is
    begin
        return g_maintenance_mode;
    end is_maintenance_mode;

end trg_support_pkg;
/
-- Compile verification
show errors package trg_support_pkg;
show errors package body trg_support_pkg;


-- Task 1.3: Test the package
-- Implementation code

begin
    begin
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Testing invalid student'
        );
    exception
        when others then
            dbms_output.put_line('sqlcode: ' || sqlcode);
            dbms_output.put_line('sqlerrm: ' || sqlerrm);

            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('test 1: pass');
            else
                dbms_output.put_line('test 1: fail');
            end if;
    end;

    begin
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Testing course capacity'
        );
    exception
        when others then
            dbms_output.put_line('sqlcode: ' || sqlcode);
            dbms_output.put_line('sqlerrm: ' || sqlerrm);

            if sqlcode = trg_support_pkg.c_err_course_full then
                dbms_output.put_line('test 2: pass');
            else
                dbms_output.put_line('test 2: fail');
            end if;
    end;
end;
/

-- Test assignment 5 utility
begin
    dbms_output.put_line(
        'grade: ' || reg_util_pkg.letter_grade(95)
    );

    dbms_output.put_line(
        'rounded score: ' || reg_util_pkg.round_score(87.3)
    );
end;
/