
-- ============================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 0: SETUP AND SQL BASELINE
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- DATABASE: XEPDB1
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 CREATE ENROLLMENT_AUDIT TABLE IF IT DOES NOT EXIST
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE '
        CREATE TABLE ENROLLMENT_AUDIT (
            audit_id       NUMBER PRIMARY KEY,
            enrollment_id  NUMBER,
            student_id     NUMBER,
            course_id      NUMBER,
            action         CHAR(1) CHECK (action IN (''I'', ''U'', ''D'')),
            old_status     VARCHAR2(20),
            new_status     VARCHAR2(20),
            old_score      NUMBER(5,2),
            new_score      NUMBER(5,2),
            old_grade      VARCHAR2(2),
            new_grade      VARCHAR2(2),
            changed_by     VARCHAR2(30) DEFAULT USER,
            changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
        )';

    DBMS_OUTPUT.PUT_LINE(
        'ENROLLMENT_AUDIT table created successfully.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN
            DBMS_OUTPUT.PUT_LINE(
                'ENROLLMENT_AUDIT already exists.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

-- ============================================================
-- CREATE ENROLLMENT_AUDIT_SEQ IF IT DOES NOT EXIST
-- ============================================================

BEGIN
    EXECUTE IMMEDIATE '
        CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
        START WITH 1
        INCREMENT BY 1
        NOCACHE
        NOCYCLE';

    DBMS_OUTPUT.PUT_LINE(
        'ENROLLMENT_AUDIT_SEQ created successfully.'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN
            DBMS_OUTPUT.PUT_LINE(
                'ENROLLMENT_AUDIT_SEQ already exists.'
            );
        ELSE
            RAISE;
        END IF;
END;
/

-- ============================================================
-- VERIFY AUDIT TABLE STRUCTURE
-- ============================================================

SELECT
    column_name,
    data_type,
    data_length,
    data_precision,
    data_scale,
    nullable,
    data_default
FROM user_tab_columns
WHERE table_name = 'ENROLLMENT_AUDIT'
ORDER BY column_id;

-- ============================================================
-- VERIFY AUDIT SEQUENCE
-- ============================================================

SELECT
    sequence_name,
    increment_by,
    cache_size,
    cycle_flag,
    last_number
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ============================================================
-- 0.2 BASELINE QUERY 1: GRADE MISMATCHES
-- ============================================================

PROMPT ==========================================
PROMPT BASELINE 1 - GRADE MISMATCHES
PROMPT ==========================================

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
        WHEN e.score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS correct_grade

FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id

WHERE e.grade IS NOT NULL
AND NVL(e.grade, '~') <>
    NVL(
        CASE
            WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            WHEN e.score IS NOT NULL THEN 'F'
            ELSE NULL
        END,
        '~'
    );

-- ============================================================
-- 0.2 BASELINE QUERY 2: COURSE CAPACITY
-- ============================================================

PROMPT ==========================================
PROMPT BASELINE 2 - COURSE CAPACITY
PROMPT ==========================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments

FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id

WHERE e.status = 'Active'

GROUP BY
    c.course_id,
    c.course_code,
    c.max_students

HAVING COUNT(e.enrollment_id) > c.max_students;

-- ============================================================
-- 0.2 BASELINE QUERY 3: STUDENT FORMATTING
-- ============================================================

PROMPT ==========================================
PROMPT BASELINE 3 - STUDENT FORMATTING
PROMPT ==========================================

SELECT
    student_id,
    first_name,
    last_name,
    email

FROM students

WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);

-- ============================================================
-- FINAL VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 0 - OBJECT VERIFICATION
PROMPT ==========================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'ENROLLMENT_AUDIT',
    'ENROLLMENT_AUDIT_SEQ'
)
ORDER BY object_type, object_name;

PROMPT ==========================================
PROMPT PHASE 0 SCRIPT COMPLETED
PROMPT ==========================================
