
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 0: Setup and Baseline
-- Student ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

-- ---------------------------------------------------------
-- 1. Create REGISTRAR_LOG table if it does not exist
-- ---------------------------------------------------------

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(30) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_action CHECK (
                    action IN (
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )
                )
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists.');
    END IF;
END;
/

-- ---------------------------------------------------------
-- 2. Create REGISTRAR_LOG_SEQ if it does not exist
-- ---------------------------------------------------------

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
            START WITH 1
            INCREMENT BY 1
            NOCACHE
            NOCYCLE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    END IF;
END;
/

-- ---------------------------------------------------------
-- 3. Baseline: Tuition for students 1001 to 1010
-- ---------------------------------------------------------

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
   AND UPPER(e.status) = 'ACTIVE'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;

-- ---------------------------------------------------------
-- 4. Baseline: Computer Science grade distribution
--    Includes ungraded enrollments
-- ---------------------------------------------------------

SELECT
    CASE
        WHEN e.grade IS NULL THEN 'Ungraded'
        ELSE e.grade
    END AS grade_category,
    COUNT(*) AS enrollment_count
FROM enrollments e
JOIN courses c
    ON e.course_id = c.course_id
WHERE UPPER(c.department) = 'COMPUTER SCIENCE'
GROUP BY
    CASE
        WHEN e.grade IS NULL THEN 'Ungraded'
        ELSE e.grade
    END
ORDER BY grade_category;

-- ---------------------------------------------------------
-- 5. Baseline: Existing standalone functions and procedures
-- ---------------------------------------------------------

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- =========================================================
-- END OF PHASE 0
-- =========================================================
