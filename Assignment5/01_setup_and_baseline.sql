
-- =====================================================
-- COURSE: INSY 8311 - Database Development with PL/SQL
-- ASSIGNMENT: Assignment 5 - Registrar Module 2.0
-- FILE: 01_setup_and_baseline.sql
-- STUDENT: Isaro Rubagumya Roxane
-- STUDENT ID: 28762
-- PURPOSE: Setup and SQL baseline
-- =====================================================


-- =====================================================
-- PHASE 0.1: CHECK AND CREATE REGISTRAR_LOG
-- =====================================================

DECLARE
    v_table_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_table_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(30) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_log_action
                CHECK (action IN (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists.');
    END IF;
END;
/

-- Check and create the sequence if it does not exist

DECLARE
    v_sequence_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_sequence_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_sequence_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE REGISTRAR_LOG_SEQ
            START WITH 1
            INCREMENT BY 1
            NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    END IF;
END;
/

-- =====================================================
-- PHASE 0.2: SQL BASELINE QUERIES
-- =====================================================


-- -----------------------------------------------------
-- QUERY 1: TUITION BASELINE
-- Students 1001 to 1010
-- -----------------------------------------------------

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;


-- -----------------------------------------------------
-- QUERY 2: GRADE DISTRIBUTION BASELINE
-- Computer Science courses
-- -----------------------------------------------------

SELECT
    c.course_code,
    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_A,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_B,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_C,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_D,
    COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_F,
    COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                    AND e.score IS NULL THEN 1 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
WHERE UPPER(c.department) = 'COMPUTER SCIENCE'
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code;


-- -----------------------------------------------------
-- QUERY 3: CURRENT STANDALONE OBJECTS
-- Functions and procedures in our schema
-- -----------------------------------------------------

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
