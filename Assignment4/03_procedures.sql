
-- QUESTION 2.1: PR_LOG_ACTION
-- PURPOSE: INSERT AN ACTION INTO REGISTRAR_LOG
-- PARAMETERS:
-- P_ACTION IN VARCHAR2
-- P_STUDENT_ID IN NUMBER
-- P_COURSE_ID IN NUMBER DEFAULT NULL
-- P_DETAILS IN VARCHAR2 DEFAULT NULL
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace procedure pr_log_action(
    p_action in varchar2,
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type default null,
    p_details in varchar2 default null
)
is
begin
    insert into registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    values (
        registrar_log_seq.nextval,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        user,
        sysdate
    );

end pr_log_action;
/

-- ===========================================
-- QUESTION 2.1: PR_LOG_ACTION TESTING
-- PURPOSE: TEST LOG INSERTION AND OPTIONAL PARAMETERS
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

-- TEST 1: PROVIDE ALL PARAMETERS

savepoint before_q21_test;

begin
    pr_log_action(
        p_action => 'ENROLL',
        p_student_id => 1001,
        p_course_id => 101,
        p_details => 'Q2.1 TEST - ALL PARAMETERS'
    );
end;
/

-- TEST 2: OMIT OPTIONAL PARAMETERS

begin
    pr_log_action(
        p_action => 'SCORE',
        p_student_id => 1001
    );
end;
/

-- DISPLAY TEST RECORDS

select
    log_id,
    action,
    student_id,
    course_id,
    details,
    logged_by,
    logged_at
from registrar_log
order by log_id desc
fetch first 2 rows only;

-- ROLLBACK TEST RECORDS

rollback to before_q21_test;

-- ===========================================
-- QUESTION 2.2: PR_ROUND_SCORE
-- PURPOSE: ROUND A SCORE TO THE NEAREST 0.5
-- PARAMETERS:
-- P_SCORE IN OUT NUMBER
-- RULE: R5
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace procedure pr_round_score(
    p_score in out number
)
is
begin
    p_score := round(p_score * 2) / 2;
end pr_round_score;
/
-- Testing the procedure
set serveroutput on;

declare
    v_score number := 87.3;
begin
    pr_round_score(v_score);
    dbms_output.put_line('rounded score: ' || v_score);
end;
/

declare
    v_score number := 91.2;
begin
    pr_round_score(v_score);
    dbms_output.put_line('rounded score: ' || v_score);
end;
/

declare
    v_score number := 80.8;
begin
    pr_round_score(v_score);
    dbms_output.put_line('rounded score: ' || v_score);
end;
/

-- ===========================================
-- QUESTION 2.3: PR_ENROLL_STUDENT
-- PURPOSE: ENROLL A STUDENT IN A COURSE
-- PARAMETERS:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- P_COURSE_ID IN COURSES.COURSE_ID%TYPE
-- P_MESSAGE OUT VARCHAR2
-- RULES: R1, R2, R3, R4, R8, R9
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace procedure pr_enroll_student(
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type,
    p_message out varchar2
)
is
    v_result varchar2(50);
    v_student_name varchar2(200);
    v_course_code courses.course_code%type;
begin
    -- CHECK WHETHER THE STUDENT CAN ENROLL
    v_result := fn_can_enroll(p_student_id, p_course_id);

    if v_result = 'OK' then

        -- GET STUDENT NAME AND COURSE CODE
        v_student_name := fn_student_name(p_student_id);

        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

        -- INSERT THE NEW ENROLLMENT
        insert into enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            status,
            score
        )
        values (
            enrollment_seq.nextval,
            p_student_id,
            p_course_id,
            sysdate,
            null,
            'Active',
            null
        );

        -- LOG THE SUCCESSFUL ENROLLMENT
        pr_log_action(
            p_action => 'ENROLL',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => 'Student enrolled successfully'
        );

        -- RETURN SUCCESS MESSAGE
        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    else

        -- LOG THE REJECTED ENROLLMENT
        pr_log_action(
            p_action => 'ENROLL_REJECTED',
            p_student_id => p_student_id,
            p_course_id => p_course_id,
            p_details => v_result
        );

        -- RETURN REJECTION MESSAGE
        p_message := 'Rejected: ' || v_result;

    end if;
end pr_enroll_student;
/
-- testing the procedure
set serveroutput on;

savepoint before_q23_test;

declare
    v_message varchar2(200);
begin
    pr_enroll_student(
        p_student_id => 1010,
        p_course_id => 103,
        p_message => v_message
    );

    dbms_output.put_line(v_message);
end;
/
-- rejection
declare
    v_message varchar2(200);
begin
    pr_enroll_student(
        p_student_id => 1001,
        p_course_id => 101,
        p_message => v_message
    );

    dbms_output.put_line(v_message);
end;
/