-- -------------------------------------------
-- Phase 3 quick test (changes are rolled back at the end)
-- -------------------------------------------
DECLARE
    v_msg     VARCHAR2(400);
    v_old     NUMBER;
    v_new     NUMBER;
    v_enr_id  enrollments.enrollment_id%TYPE;
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_msg);       -- by ID
    DBMS_OUTPUT.PUT_LINE(v_msg);

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);   -- by code
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -- find the enrollment just created (never type the ID)
    SELECT enrollment_id INTO v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA 1010: ' || v_old || ' -> ' || v_new);

    registrar_pkg.print_session_summary;
END;
/

ROLLBACK;