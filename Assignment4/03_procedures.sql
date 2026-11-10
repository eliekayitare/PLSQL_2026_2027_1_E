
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