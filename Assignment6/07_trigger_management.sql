-- ============================================================================
-- File: 07_trigger_management.sql
-- Phase 5.2: DBA Trigger Management, Audit Toggle Test, and Baseline Recheck
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

SET SERVEROUTPUT ON;

-- 1. list all triggers from USER_TRIGGERS
SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM
    user_triggers
ORDER BY
    table_name,
    trigger_name;

ALTER TRIGGER trg_enrollments_audit DISABLE;

DECLARE
    v_before_cnt NUMBER := 0;
    v_after_cnt  NUMBER := 0;
BEGIN
    SELECT COUNT(*)
      INTO v_before_cnt
      FROM enrollment_audit
     WHERE enrollment_id = 1;

    UPDATE enrollments
       SET score = score
     WHERE enrollment_id = 1;

    SELECT COUNT(*)
      INTO v_after_cnt
      FROM enrollment_audit
     WHERE enrollment_id = 1;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment 1 audit rows before=' || v_before_cnt ||
        ', after=' || v_after_cnt ||
        ' (rows updated=' || SQL%ROWCOUNT || ')'
    );
END;
/

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
FROM
    user_triggers
ORDER BY
    trigger_name;

SELECT
    object_name,
    object_type,
    status
FROM
    user_objects
WHERE
    object_name IN (
        'TRG_SUPPORT_PKG',
        'REG_UTIL_PKG',
        'REPORT_PKG',
        'TRG_STUDENTS_VALIDATE',
        'TRG_ENROLLMENTS_BEFORE_INSERT',
        'TRG_ENROLLMENTS_SCORE',
        'TRG_COURSES_PROTECT',
        'TRG_ENROLLMENTS_AUDIT',
        'TRG_STUDENTS_STATUS_CASCADE',
        'TRG_ENROLLMENTS_CAPACITY',
        'TRG_ENROLLMENTS_MAINTENANCE'
    )
ORDER BY
    object_type,
    object_name;

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS expected_grade
FROM
    enrollments e
JOIN
    students s ON e.student_id = s.student_id
JOIN
    courses c ON e.course_id = c.course_id
WHERE
    e.score IS NOT NULL
    AND NVL(e.grade, '~') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY
    e.enrollment_id;

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM
    courses c
JOIN
    enrollments e
       ON c.course_id = e.course_id
      AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING
    COUNT(e.enrollment_id) > NVL(c.max_students, 0)
ORDER BY
    c.course_code;

SELECT
    s.student_id,
    s.first_name,
    INITCAP(s.first_name) AS expected_first_name,
    s.last_name,
    INITCAP(s.last_name)  AS expected_last_name,
    s.email,
    LOWER(s.email)        AS expected_email
FROM
    students s
WHERE
    NVL(s.first_name, '~') <> NVL(INITCAP(s.first_name), '~')
    OR NVL(s.last_name, '~') <> NVL(INITCAP(s.last_name), '~')
    OR NVL(s.email, '~') <> NVL(LOWER(s.email), '~')
ORDER BY
    s.student_id;