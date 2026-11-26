-- ============================================================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TASK 0.1: Create Audit Table and Sequence (Idempotent)
-- Checks if ENROLLMENT_AUDIT exists before creating it.
-- Works on both fresh databases AND existing lab environments.
-- ===========================================
DECLARE
    v_table_exists NUMBER;
    v_seq_exists   NUMBER;
BEGIN
    -- Check for audit table
    SELECT COUNT(*) INTO v_table_exists 
    FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
    
    IF v_table_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE TABLE enrollment_audit (
            audit_id      NUMBER PRIMARY KEY,
            enrollment_id NUMBER,
            student_id    NUMBER,
            course_id     NUMBER,
            action        CHAR(1),
            old_status    VARCHAR2(20),
            new_status    VARCHAR2(20),
            old_score     NUMBER(5,2),
            new_score     NUMBER(5,2),
            old_grade     VARCHAR2(2),
            new_grade     VARCHAR2(2),
            changed_by    VARCHAR2(30) DEFAULT USER,
            changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP,
            CONSTRAINT chk_audit_action CHECK (action IN (''I'', ''U'', ''D''))
        )';
        DBMS_OUTPUT.PUT_LINE('✅ Created ENROLLMENT_AUDIT table');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ℹ️  ENROLLMENT_AUDIT already exists - skipping creation');
    END IF;
    
    -- Check for sequence
    SELECT COUNT(*) INTO v_seq_exists 
    FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    
    IF v_seq_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('✅ Created ENROLLMENT_AUDIT_SEQ sequence');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ℹ️  ENROLLMENT_AUDIT_SEQ already exists - skipping creation');
    END IF;
END;
/

-- Verify creation/skipping
SELECT 'AUDIT_TABLE' AS obj_type, COUNT(*) AS status FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT'
UNION ALL
SELECT 'AUDIT_SEQUENCE', COUNT(*) FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ===========================================
-- TASK 0.2(a): Grade Mismatches Baseline
-- Finds graded enrollments where stored GRADE != calculated grade from SCORE.
-- Uses CASE to calculate correct grade per Rule R6.
-- Record row count in README before triggers fix this.
-- ===========================================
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
    END AS correct_grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
AND e.grade != CASE 
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;

-- ===========================================
-- TASK 0.2(b): Capacity Check Baseline
-- Finds courses where Active enrollments > max_students.
-- Empty result is valid; record "0 rows" in README if so.
-- ===========================================
SELECT 
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    COUNT(e.enrollment_id) - c.max_students AS over_capacity_by
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY over_capacity_by DESC;

-- ===========================================
-- TASK 0.2(c): Formatting Check Baseline
-- Finds students with improperly formatted names or emails.
-- Names should be INITCAP, emails should be LOWER.
-- Record row count in README before trg_students_validate fixes this.
-- ===========================================
SELECT 
    student_id,
    first_name,
    last_name,
    email,
    CASE WHEN first_name != INITCAP(TRIM(first_name)) THEN 'NAME' ELSE NULL END AS name_issue,
    CASE WHEN last_name != INITCAP(TRIM(last_name)) THEN 'NAME' ELSE NULL END AS name_issue2,
    CASE WHEN email != LOWER(TRIM(email)) THEN 'EMAIL' ELSE NULL END AS email_issue
FROM students
WHERE first_name != INITCAP(TRIM(first_name))
   OR last_name != INITCAP(TRIM(last_name))
   OR email != LOWER(TRIM(email))
ORDER BY student_id;