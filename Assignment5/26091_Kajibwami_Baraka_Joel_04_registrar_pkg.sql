set serveroutput on;


-- ===========================================
-- package: registrar_pkg
-- purpose: enrollment, scores and gpa
-- public: enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session
-- author: KAJIBWAMI BARAKA Joel id: 26091
-- ===========================================

create or replace package registrar_pkg as

    procedure enroll_student(
        p_student_id in number,
        p_course_id in number,
        p_message out varchar2
    );

    procedure enroll_student(
        p_student_id in number,
        p_course_code in varchar2,
        p_message out varchar2
    );

    procedure record_score(
        p_enrollment_id in number,
        p_score in number,
        p_message out varchar2
    );

    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa out number,
        p_new_gpa out number
    );

    procedure print_session_summary;

    procedure reset_session;

end registrar_pkg;
/


-- Private routine and important database details before completing the package body
-- check enrollment table definition
desc enrollments;

-- check sequences
select sequence_name
from user_sequences
order by sequence_name;

-- check enrollment triggers
select
    trigger_name,
    status,
    triggering_event
from user_triggers
where table_name = 'ENROLLMENTS';

-- check identity columns
select
    column_name,
    generation_type
from user_tab_identity_cols
where table_name = 'ENROLLMENTS';


