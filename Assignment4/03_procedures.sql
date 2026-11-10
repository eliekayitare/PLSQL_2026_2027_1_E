-- =====================================================
--PHASE 2 - 1.1
-- Q2.1: PR_LOG_ACTION
-- Purpose: Records registrar actions in REGISTRAR_LOG.
-- Parameters:
--   p_action     IN - Action performed.
--   p_student_id IN - Student involved.
--   p_course_id  IN - Course involved (optional).
--   p_details    IN - Additional information (optional).
-- Returns: No return value.
-- Rules: Uses REGISTRAR_LOG_SEQ to generate log IDs.
-- Author: Umwali Keza Kenia - 29079
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END;
/

-- ===========================================
-- TEST 1: Test PR_LOG_ACTION
-- Purpose: Insert a sample registrar log record.
-- Expected: One new log record is created.
-- ===========================================

BEGIN
    pr_log_action(
        p_action     => 'ENROLL',
        p_student_id => 1001,
        p_course_id  => 101,
        p_details    => 'Testing registrar log procedure'
    );
END;
/
-- ===========================================
-- TEST 2: Verify the inserted log record
-- Purpose: Confirm that the action was recorded.
-- Expected: One ENROLL record for student 1001.
-- ===========================================

SELECT
    log_id,
    action,
    student_id,
    course_id,
    details,
    logged_by,
    logged_at
FROM registrar_log
WHERE details = 'Testing registrar log procedure';


-- =====================================================
-- PHASE 2 - 2.2
-- Q2.2: PR_ROUND_SCORE
-- Purpose: Rounds a score to the nearest 0.5.
-- Parameters:
--   p_score IN OUT - Score before and after rounding.
-- Returns: Updated score through the IN OUT parameter.
-- Rules: Rounds scores to the nearest 0.5.
-- Author: Umwali Keza Kenia - 29079
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- ===========================================
-- TEST 1: Test PR_ROUND_SCORE
-- Purpose: Verify rounding to the nearest 0.5.
-- Expected: 87.3 becomes 87.5.
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/