-- ============================================================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TASK 0.1: Create Log Table and Sequence (Idempotent)
-- Checks if REGISTRAR_LOG exists before creating it.
-- Works on both fresh databases AND existing Assignment 4 databases.
-- ===========================================
DECLARE
    v_table_exists NUMBER;
    v_seq_exists   NUMBER;
BEGIN
    -- Check for table
    SELECT COUNT(*) INTO v_table_exists 
    FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
    
    IF v_table_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE TABLE registrar_log (
            log_id      NUMBER PRIMARY KEY,
            action      VARCHAR2(30) NOT NULL,
            student_id  NUMBER,
            course_id   NUMBER,
            details     VARCHAR2(400),
            logged_by   VARCHAR2(30) DEFAULT USER,
            logged_at   DATE DEFAULT SYSDATE,
            CONSTRAINT chk_registrar_action 
                CHECK (action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE''))
        )';
        DBMS_OUTPUT.PUT_LINE('✅ Created REGISTRAR_LOG table');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ℹ️  REGISTRAR_LOG already exists - skipping creation');
    END IF;
    
    -- Check for sequence
    SELECT COUNT(*) INTO v_seq_exists 
    FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    
    IF v_seq_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('✅ Created REGISTRAR_LOG_SEQ sequence');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ℹ️  REGISTRAR_LOG_SEQ already exists - skipping creation');
    END IF;
END;
/

-- Verify creation/skipping
SELECT 'LOG_TABLE' AS obj_type, COUNT(*) AS status FROM user_tables WHERE table_name = 'REGISTRAR_LOG'
UNION ALL
SELECT 'LOG_SEQUENCE', COUNT(*) FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- ===========================================
-- TASK 0.2(a): Tuition Baseline
-- Shows expected tuition for students 1001-1010 using plain SQL.
-- Will be compared with report_pkg.tuition_for_student() in Phase 4.
-- Students with no Active enrollments must show 0 credits and 0 tuition.
-- ===========================================
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END) AS total_credits,
    SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
LEFT JOIN courses c ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- ===========================================
-- TASK 0.2(b): Grade Distribution Baseline
-- Shows A/B/C/D/F counts per CS course calculated from SCORE (not stored GRADE).
-- Will be compared with pr_course_report output in Phase 4.
-- Includes ungraded enrollment count as required.
-- ===========================================
SELECT 
    c.course_code,
    SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END) AS grade_a,
    SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS grade_b,
    SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS grade_c,
    SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS grade_d,
    SUM(CASE WHEN e.score < 60 AND e.score IS NOT NULL THEN 1 ELSE 0 END) AS grade_f,
    SUM(CASE WHEN e.score IS NULL THEN 1 ELSE 0 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

-- ===========================================
-- TASK 0.2(c): Current Objects Snapshot
-- Lists all standalone functions/procedures that packages will replace.
-- These should become INVALID after packages are created and retired in Phase 5.
-- ===========================================
SELECT 
    object_name,
    object_type,
    status,
    created
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND object_name LIKE 'FN_%' OR object_name LIKE 'PR_%'
ORDER BY object_type, object_name;