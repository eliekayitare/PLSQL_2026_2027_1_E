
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
-- ROLLBACK TEST RECORDS
rollback to before_q23_test;


-- ===========================================
-- QUESTION 2.4: PR_RECORD_SCORE
-- PURPOSE: RECORD A STUDENT'S SCORE AND GRADE
-- PARAMETERS:
-- P_ENROLLMENT_ID IN ENROLLMENTS.ENROLLMENT_ID%TYPE
-- P_SCORE IN ENROLLMENTS.SCORE%TYPE
-- P_MESSAGE OUT VARCHAR2
-- RULES: R5, R6, R8, R9
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace procedure pr_record_score(
    p_enrollment_id in enrollments.enrollment_id%type,
    p_score in enrollments.score%type,
    p_message out varchar2
)
is
    v_student_id enrollments.student_id%type;
    v_course_id enrollments.course_id%type;
    v_old_score enrollments.score%type;
    v_new_score enrollments.score%type;
    v_grade enrollments.grade%type;
begin
    -- GET THE EXISTING ENROLLMENT DETAILS
    begin
        select student_id, course_id, score
        into v_student_id, v_course_id, v_old_score
        from enrollments
        where enrollment_id = p_enrollment_id;

    exception
        when no_data_found then
            pr_log_action(
                p_action => 'SCORE_REJECTED',
                p_student_id => null,
                p_course_id => null,
                p_details => 'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';
            return;
    end;

    -- CHECK WHETHER THE SCORE IS VALID
    if p_score is null or p_score < 0 or p_score > 100 then

        pr_log_action(
            p_action => 'SCORE_REJECTED',
            p_student_id => v_student_id,
            p_course_id => v_course_id,
            p_details => 'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Score must be between 0 and 100';

    else

        -- ROUND THE SCORE TO THE NEAREST 0.5
        v_new_score := p_score;
        pr_round_score(v_new_score);

        -- GET THE LETTER GRADE
        v_grade := fn_letter_grade(v_new_score);

        -- UPDATE THE ENROLLMENT
        update enrollments
        set score = v_new_score,
            grade = v_grade
        where enrollment_id = p_enrollment_id;

        -- CHECK WHETHER THE UPDATE WAS SUCCESSFUL
        if sql%rowcount = 0 then

            pr_log_action(
                p_action => 'SCORE_REJECTED',
                p_student_id => v_student_id,
                p_course_id => v_course_id,
                p_details => 'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';

        else

            -- LOG THE OLD AND NEW SCORES
            pr_log_action(
                p_action => 'SCORE',
                p_student_id => v_student_id,
                p_course_id => v_course_id,
                p_details => 'Old score: ' ||
                    nvl(to_char(v_old_score), 'NULL') ||
                    ', New score: ' || to_char(v_new_score)
            );

            -- RETURN SUCCESS MESSAGE
            p_message := 'Score saved: ' || v_new_score ||
                         ' (' || v_grade || ')';

        end if;
    end if;

end pr_record_score;
/

-- ===========================================
-- QUESTION 2.4: PR_RECORD_SCORE TESTING
-- ===========================================
SET SERVEROUTPUT ON;

SAVEPOINT before_q24_test;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    -- TEST 1: VALID SCORE
    pr_record_score(
        p_enrollment_id => 81,
        p_score => 87.3,
        p_message => v_message
    );
    DBMS_OUTPUT.PUT_LINE('TEST 1: ' || v_message);

    -- TEST 2: INVALID SCORE
    pr_record_score(
        p_enrollment_id => 82,
        p_score => 105,
        p_message => v_message
    );
    DBMS_OUTPUT.PUT_LINE('TEST 2: ' || v_message);

    -- TEST 3: ENROLLMENT DOES NOT EXIST
    pr_record_score(
        p_enrollment_id => 9999,
        p_score => 80,
        p_message => v_message
    );
    DBMS_OUTPUT.PUT_LINE('TEST 3: ' || v_message);
END;
/

-- CHECK THE UPDATED ENROLLMENT
SELECT enrollment_id, student_id, course_id, score, grade
FROM enrollments
WHERE enrollment_id IN (81, 82);

-- CHECK THE LOGS
SELECT action, student_id, course_id, details
FROM registrar_log
ORDER BY log_id DESC
FETCH FIRST 3 ROWS ONLY;

-- UNDO THE TEST CHANGES
ROLLBACK TO before_q24_test;

-- ===========================================
-- QUESTION 2.5: PR_RECALCULATE_GPA
-- PURPOSE: RECALCULATE A STUDENT'S GPA
-- PARAMETERS:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- P_OLD_GPA OUT STUDENTS.GPA%TYPE
-- P_NEW_GPA OUT STUDENTS.GPA%TYPE
-- RULES: R7, R8, R9
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    -- GET THE CURRENT GPA
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- CHECK WHETHER THE STUDENT HAS GRADED COURSES
    v_average := fn_student_average(p_student_id);

    IF v_average IS NULL THEN

        -- NO GRADED COURSES: KEEP THE CURRENT GPA
        p_new_gpa := p_old_gpa;

    ELSE

        -- CALCULATE THE NEW GPA
        p_new_gpa := LEAST(ROUND(v_average / 25, 2), 4);

        -- UPDATE ONLY IF THE GPA HAS CHANGED
        IF NVL(p_new_gpa, -1) <> NVL(p_old_gpa, -1) THEN

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            -- RECORD THE GPA CHANGE
            pr_log_action(
                p_action => 'GPA_UPDATE',
                p_student_id => p_student_id,
                p_details => 'Old GPA: ' ||
                    NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                    ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

        END IF;

    END IF;

END pr_recalculate_gpa;
/
-- Testing the procedure

SET SERVEROUTPUT ON;

SAVEPOINT before_q25_test;

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa => v_old_gpa,
        p_new_gpa => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('TEST 1: GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

-- VERIFY THE UPDATED GPA
SELECT student_id, gpa
FROM students
WHERE student_id = 1001;

-- VERIFY THE GPA UPDATE LOG
SELECT action, student_id, details
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id DESC
FETCH FIRST 3 ROWS ONLY;

-- RESTORE ORIGINAL DATA
ROLLBACK TO before_q25_test;





