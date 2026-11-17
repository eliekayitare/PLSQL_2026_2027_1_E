--Phase 3.4: Registration Day Integration Test.
--Step 1
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

--Step 2: Test enrollment requests
SET SERVEROUTPUT ON;
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1010,103,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(1001,101,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(1016,110,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(1049,104,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(1020,115,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(9999,101,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_enroll_student(1030,999,v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--Step 3: Test score recording
SET SERVEROUTPUT ON;
DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(1, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_record_score(2, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_record_score(3, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_record_score(4, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

