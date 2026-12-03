
SET SERVEROUTPUT ON;

PROMPT =====================================================
PROMPT ASSIGNMENT 5 - PHASE 0
PROMPT SETUP AND SQL BASELINE
PROMPT =====================================================

-- =====================================================
-- 0.1 REGISTRAR_LOG TABLE
-- Keep the existing table if it already exists.
-- =====================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL
                    CHECK (action IN (
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )),
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(30) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE
            ';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - preserved.');
    END IF;
END;
/

-- =====================================================
-- 0.1 REGISTRAR_LOG_SEQ
-- Keep the existing sequence if it already exists.
-- =====================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE REGISTRAR_LOG_SEQ
            START WITH 1
            INCREMENT BY 1
            NOCACHE
        ';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - preserved.');
    END IF;
END;
/

-- =====================================================
-- 0.2 BASELINE 1
-- TUITION FOR STUDENTS 1001 TO 1010
-- Active enrollments only
-- Students with no enrollments must show zero.
-- =====================================================

PROMPT
PROMPT --- TUITION BASELINE ---

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    NVL(e.active_enrollments, 0) AS active_enrollments,
    NVL(e.total_credits, 0) AS total_credits,
    NVL(e.total_credits, 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN (
    SELECT
        en.student_id,
        COUNT(en.enrollment_id) AS active_enrollments,
        SUM(c.credits) AS total_credits
    FROM enrollments en
    JOIN courses c
        ON c.course_id = en.course_id
    WHERE en.status = 'Active'
    GROUP BY en.student_id
) e
    ON e.student_id = s.student_id
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- =====================================================
-- 0.2 BASELINE 2
-- COMPUTER SCIENCE GRADE DISTRIBUTION
-- Grades calculated from SCORE, not stored GRADE.
-- =====================================================

PROMPT
PROMPT --- COMPUTER SCIENCE GRADE DISTRIBUTION ---

SELECT
    c.course_code,
    SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END) AS grade_a,
    SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS grade_b,
    SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS grade_c,
    SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS grade_d,
    SUM(CASE WHEN e.score < 60 AND e.score IS NOT NULL THEN 1 ELSE 0 END) AS grade_f,
    SUM(CASE WHEN e.score IS NULL THEN 1 ELSE 0 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

-- =====================================================
-- 0.2 BASELINE 3
-- CURRENT STANDALONE FUNCTIONS AND PROCEDURES
-- These are the objects the packages will replace.
-- =====================================================

PROMPT
PROMPT --- EXISTING FUNCTIONS AND PROCEDURES ---

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- =====================================================
-- PHASE 0 VERIFICATION
-- =====================================================

PROMPT
PROMPT --- REGISTRAR_LOG VERIFICATION ---

SELECT
    table_name
FROM user_tables
WHERE table_name = 'REGISTRAR_LOG';

PROMPT
PROMPT --- REGISTRAR_LOG COLUMN VERIFICATION ---

SELECT
    column_name,
    data_type,
    nullable,
    data_default
FROM user_tab_columns
WHERE table_name = 'REGISTRAR_LOG'
ORDER BY column_id;

PROMPT
PROMPT --- REGISTRAR_LOG_SEQ VERIFICATION ---

SELECT
    sequence_name,
    increment_by,
    cache_size
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

PROMPT
PROMPT =====================================================
PROMPT PHASE 0 FINISHED
PROMPT =====================================================
