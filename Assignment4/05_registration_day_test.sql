-- =====================================================
-- 1. PREPARE TEST DATA
-- Purpose : Temporarily modify records for integration testing.
-- Rules   : R1, R3, R9
-- =====================================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- =====================================================
-- 2. PROCESS SEVEN ENROLLMENT REQUESTS
-- Purpose : Test successful and rejected enrollments.
-- Rules   : R1, R2, R3, R4, R8, R9
-- =====================================================

DECLARE
    v_message VARCHAR2(200);
BEGIN
    FOR request_rec IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 1001, 101 FROM dual
        UNION ALL
        SELECT 1016, 110 FROM dual
        UNION ALL
        SELECT 1049, 104 FROM dual
        UNION ALL
        SELECT 1020, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            request_rec.student_id,
            request_rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;
END;
/
-- =====================================================
-- 3. TEST SCORE RECORDING
-- Purpose : Test valid scores, invalid scores and missing enrollments.
-- Rules   : R5, R6, R8, R9
-- =====================================================

DECLARE
    v_enrollment_id NUMBER;
    v_message       VARCHAR2(200);
BEGIN
    -- Test 1: Score for newly enrolled student 1010.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    -- Test 2: Valid score for enrollment 3.
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- Test 3: Invalid score for enrollment 5.
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    -- Test 4: Nonexistent enrollment 9999.
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);
END;
/
-- =====================================================
-- 4. TEST GPA RECALCULATION
-- Purpose : Recalculate GPA for students 1001 and 1010.
-- Rules   : R7, R8, R9
-- =====================================================

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    -- Test 1: Student 1001.
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 - Old GPA: ' || v_old_gpa ||
        ', New GPA: ' || v_new_gpa
    );

    -- Test 2: Student 1010.
    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 - Old GPA: ' || v_old_gpa ||
        ', New GPA: ' || v_new_gpa
    );
END;
/
-- =====================================================
-- 5. GENERATE COMPUTER SCIENCE REPORT
-- Purpose : Display course details and grade distribution.
-- Rules   : R6, R9
-- =====================================================

BEGIN
    pr_course_report('Computer Science');
END;
/
-- =====================================================
-- 6. VERIFY REGISTRAR LOG COUNTS
-- Purpose : Check the number of recorded actions.
-- Rules   : R8
-- =====================================================

SELECT
    action,
    COUNT(*) AS total_actions
FROM registrar_log
GROUP BY action
ORDER BY action;
-- =====================================================
-- 7. VERIFY DATABASE OBJECTS
-- Purpose : Confirm all required functions and procedures are VALID.
-- =====================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND object_name IN (
      'FN_LETTER_GRADE',
      'FN_STUDENT_NAME',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL',
      'PR_LOG_ACTION',
      'PR_ROUND_SCORE',
      'PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE',
      'PR_RECALCULATE_GPA',
      'PR_RECALCULATE_ALL_GPAS',
      'PR_COURSE_REPORT'
  )
ORDER BY object_type, object_name;

-- =====================================================
-- 8. BATCH GPA RECALCULATION TEST
-- Purpose : Test batch GPA recalculation using the
--           default minimum of one graded course.
-- Rules   : R7, R9
-- =====================================================

VARIABLE v_changed_batch NUMBER;
VARIABLE v_unchanged_batch NUMBER;

BEGIN
    pr_recalculate_all_gpas(
        p_changed   => :v_changed_batch,
        p_unchanged => :v_unchanged_batch
    );
END;
/

PRINT v_changed_batch;
PRINT v_unchanged_batch;


-- =====================================================
-- 9. BATCH GPA RECALCULATION WITH MINIMUM 3
-- Purpose : Test batch recalculation with at least
--           three graded courses.
-- Rules   : R7, R9
-- =====================================================

VARIABLE v_changed_min3 NUMBER;
VARIABLE v_unchanged_min3 NUMBER;

BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => :v_changed_min3,
        p_unchanged  => :v_unchanged_min3
    );
END;
/

PRINT v_changed_min3;
PRINT v_unchanged_min3;


-- =====================================================
-- 10. COURSE REPORT - COMPUTER SCIENCE
-- Purpose : Test report using a positional parameter.
-- =====================================================

BEGIN
    pr_course_report('Computer Science');
END;
/


-- =====================================================
-- 11. COURSE REPORT - ENGLISH
-- Purpose : Test report using a named parameter.
-- =====================================================

BEGIN
    pr_course_report(p_department => 'English');
END;
/


-- =====================================================
-- 12. COURSE REPORT - ALL DEPARTMENTS
-- Purpose : Test report using the default parameter.
-- =====================================================

BEGIN
    pr_course_report;
END;
/


-- =====================================================
-- 13. ROLLBACK AND VERIFY ORIGINAL DATA
-- Purpose : Restore original database records after testing.
-- Rules   : R9
-- =====================================================

ROLLBACK;


-- =====================================================
-- 14. VERIFY ORIGINAL ENROLLMENT COUNT
-- =====================================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;


-- =====================================================
-- 15. VERIFY REGISTRAR LOG ROLLBACK
-- =====================================================

SELECT COUNT(*) AS total_log_records
FROM registrar_log;


-- =====================================================
-- 16. VERIFY STUDENT STATUS
-- =====================================================

SELECT student_id, status
FROM students
WHERE student_id = 1049;


-- =====================================================
-- 17. VERIFY ORIGINAL COURSE CAPACITY
-- =====================================================

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;