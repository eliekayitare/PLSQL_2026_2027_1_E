-- ============================================================================
-- Assignment 4 - Phase 4: Registration Day Integration Test
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

SET SERVEROUTPUT ON

DECLARE
    TYPE t_req IS RECORD (
        test_id    VARCHAR2(10),
        student_id NUMBER,
        course_id  NUMBER
    );
    TYPE t_req_tab IS TABLE OF t_req;

    v_reqs t_req_tab := t_req_tab(
        t_req('T1', 1010, 103),
        t_req('T2', 1001, 101),
        t_req('T3', 1016, 110),
        t_req('T4', 1049, 104),
        t_req('T5', 1020, 115),
        t_req('T6', 9999, 101),
        t_req('T7', 1030, 999)
    );

    v_msg         VARCHAR2(400);
    v_enr_1010_id enrollments.enrollment_id%TYPE;
    v_old_gpa     students.gpa%TYPE;
    v_new_gpa     students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STEP 1: Set test conditions ===');
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('=== STEP 2: Process enrollment requests ===');
    FOR r IN (
        SELECT test_id, student_id, course_id
        FROM (
            SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
            SELECT 'T2', 1001, 101 FROM dual UNION ALL
            SELECT 'T3', 1016, 110 FROM dual UNION ALL
            SELECT 'T4', 1049, 104 FROM dual UNION ALL
            SELECT 'T5', 1020, 115 FROM dual UNION ALL
            SELECT 'T6', 9999, 101 FROM dual UNION ALL
            SELECT 'T7', 1030, 999 FROM dual
        )
    ) LOOP
        pr_enroll_student(
            p_student_id => r.student_id,
            p_course_id  => r.course_id,
            p_message    => v_msg
        );
        DBMS_OUTPUT.PUT_LINE(r.test_id || ' (' || r.student_id || ' -> ' || r.course_id || '): ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== STEP 3: Record scores ===');
    SELECT MAX(enrollment_id)
      INTO v_enr_1010_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id = 103;

    pr_record_score(p_enrollment_id => v_enr_1010_id, p_score => 87.3, p_message => v_msg);
    DBMS_OUTPUT.PUT_LINE('T8 (1010 in 103, id=' || NVL(TO_CHAR(v_enr_1010_id), 'NULL') || '): ' || v_msg);

    pr_record_score(p_enrollment_id => 3, p_score => 91.2, p_message => v_msg);
    DBMS_OUTPUT.PUT_LINE('T9 (enrollment 3): ' || v_msg);

    pr_record_score(p_enrollment_id => 5, p_score => 105, p_message => v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 (enrollment 5, score 105): ' || v_msg);

    pr_record_score(p_enrollment_id => 9999, p_score => 80, p_message => v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 (enrollment 9999): ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('=== STEP 4: Recalculate GPAs for 1001 and 1010 ===');
    pr_recalculate_gpa(p_student_id => 1001, p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 (Student 1001): ' || TO_CHAR(v_old_gpa, 'FM990.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    pr_recalculate_gpa(p_student_id => 1010, p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 (Student 1010): ' || TO_CHAR(v_old_gpa, 'FM990.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    DBMS_OUTPUT.PUT_LINE('=== STEP 5: Course report for Computer Science ===');
    pr_course_report('Computer Science');
END;
/

PROMPT === STEP 6A: REGISTRAR_LOG counts for this run ===
SELECT action, COUNT(*) AS row_count
  FROM registrar_log
 GROUP BY action
 ORDER BY action;

PROMPT === STEP 6B: USER_OBJECTS validity check ===
SELECT object_type, object_name, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;

PROMPT === STEP 7: ROLLBACK and post-rollback verification ===
ROLLBACK;

SELECT COUNT(*) AS enrollments_count FROM enrollments;
SELECT COUNT(*) AS log_rows_after_rollback FROM registrar_log;