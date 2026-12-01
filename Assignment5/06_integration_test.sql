-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Purpose : Phase 5.1 end-to-end integration test
--           for Registrar Module 2.0 (P1-P15)
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 140;



SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 140;


BEGIN
    registrar_pkg.reset_session;
END;
/

-- ============================================================================
-- P1 to P13: Single transaction integration test
-- ============================================================================
DECLARE
    v_msg          VARCHAR2(400);
    v_p1_enr_id    enrollments.enrollment_id%TYPE;
    v_seats_id     NUMBER;
    v_seats_code   NUMBER;
    v_score_before enrollments.score%TYPE;
    v_score_after  enrollments.score%TYPE;
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;
    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;
BEGIN
   
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;


    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  | ' || v_msg);

 
    SELECT enrollment_id
      INTO v_p1_enr_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  | ' || v_msg);

    
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  | ' || v_msg);

   
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  | ' || v_msg);

   
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  | ' || v_msg);

   
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  | ' || v_msg);

    
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7  | seats_left(103)=' || v_seats_id ||
                         ', seats_left(''CS202'')=' || v_seats_code);

    
    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  | (enrollment_id=' || v_p1_enr_id || ') ' || v_msg);

    
    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_score_after  FROM enrollments WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('P9  | ' || v_msg ||
                         ' | score before=' || NVL(TO_CHAR(v_score_before), 'NULL') ||
                         ', after=' || NVL(TO_CHAR(v_score_after), 'NULL'));

 
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 | GPA ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                         ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

   
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11 | 1001=' || reg_util_pkg.format_rwf(v_tuition_1001) ||
                         ', 1010=' || reg_util_pkg.format_rwf(v_tuition_1010));

    
    DBMS_OUTPUT.PUT_LINE('P12 | Session summary before reset:');
    registrar_pkg.print_session_summary;

 
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13 | Session summary after reset:');
    registrar_pkg.print_session_summary;
END;
/
-- ============================================================================
-- P14: Attempt to call private function can_enroll from outside registrar_pkg
-- ============================================================================
DECLARE
    v_test VARCHAR2(50);
BEGIN
    v_test := registrar_pkg.can_enroll(1010, 103);
END;
/
-- ============================================================================
-- P15 
-- ============================================================================
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback
  FROM enrollments;

SELECT COUNT(*) AS registrar_log_rows_after_rollback
  FROM registrar_log;


BEGIN
    DBMS_OUTPUT.PUT_LINE('Post-ROLLBACK session summary:');
    registrar_pkg.print_session_summary;
END;
/

