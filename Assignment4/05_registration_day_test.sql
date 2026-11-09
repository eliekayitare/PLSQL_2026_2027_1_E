
-- ==========================================
-- PHASE 4: REGISTRATION DAY TEST
-- Purpose: Test the registrar procedures
-- Student: 1010 - Jack Anderson
-- Course: 103 - CS202
-- ==========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(4000);
    v_enrollment_id ENROLLMENTS.ENROLLMENT_ID%TYPE;
    v_old_gpa       STUDENTS.GPA%TYPE;
    v_new_gpa       STUDENTS.GPA%TYPE;
    v_log_count     NUMBER;
BEGIN
    -- 1. Test successful enrollment
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('Enrollment test: ' || v_message);

    -- 2. Test duplicate enrollment
    pr_enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('Duplicate test: ' || v_message);

    -- 3. Get the new enrollment ID
    SELECT MAX(ENROLLMENT_ID)
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE STUDENT_ID = 1010
      AND COURSE_ID = 103
      AND STATUS = 'Active';

    -- 4. Record the student's score
    pr_record_score(v_enrollment_id, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Score test: ' || v_message);

    -- 5. Recalculate the student's GPA
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);

    -- 6. Check registrar log entries
    SELECT COUNT(*)
    INTO v_log_count
    FROM REGISTRAR_LOG
    WHERE STUDENT_ID = 1010;

    DBMS_OUTPUT.PUT_LINE('Registrar log entries: ' || v_log_count);

    -- 7. Undo all test changes
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Test completed. Changes rolled back.');
END;
/
