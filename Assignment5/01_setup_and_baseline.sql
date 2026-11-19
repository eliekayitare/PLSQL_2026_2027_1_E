SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 CHECK AND CREATE REGISTRAR LOG TABLE AND SEQUENCE
-- ============================================================

DECLARE
    v_count      NUMBER;
    v_next_value NUMBER;
BEGIN

    SELECT COUNT(*)
    INTO v_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                LOG_ID     NUMBER PRIMARY KEY,
                ACTION     VARCHAR2(30) NOT NULL,
                STUDENT_ID NUMBER,
                COURSE_ID  NUMBER,
                DETAILS    VARCHAR2(400),
                LOGGED_BY  VARCHAR2(128) DEFAULT USER,
                LOGGED_AT  DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_action
                CHECK (ACTION IN (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists. Keeping it.');
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN

        -- Start after the largest existing log ID
        SELECT NVL(MAX(LOG_ID), 0) + 1
        INTO v_next_value
        FROM REGISTRAR_LOG;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE REGISTRAR_LOG_SEQ
             START WITH ' || TO_CHAR(v_next_value) ||
            ' INCREMENT BY 1 NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists. Keeping it.');
    END IF;

END;
/


SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME = 'REGISTRAR_LOG';

SELECT SEQUENCE_NAME, LAST_NUMBER
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

-- ============================================================
-- 0.2 BASELINE QUERY 1: TUITION
-- ============================================================


SELECT
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME,
    COUNT(e.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,
    NVL(SUM(c.CREDITS), 0) AS TOTAL_CREDITS,
    NVL(SUM(c.CREDITS), 0) * 150000 AS TUITION_RWF
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e
    ON s.STUDENT_ID = e.STUDENT_ID
    AND e.STATUS = 'Active'
LEFT JOIN COURSES c
    ON e.COURSE_ID = c.COURSE_ID
WHERE s.STUDENT_ID BETWEEN 1001 AND 1010
GROUP BY
    s.STUDENT_ID,
    s.FIRST_NAME,
    s.LAST_NAME
ORDER BY s.STUDENT_ID;

-- ============================================================
-- BASELINE QUERY 2: COMPUTER SCIENCE GRADE DISTRIBUTION
-- ============================================================


SELECT
    c.COURSE_CODE,

    SUM(CASE WHEN e.SCORE >= 90
             THEN 1 ELSE 0 END) AS GRADE_A,

    SUM(CASE WHEN e.SCORE >= 80 AND e.SCORE < 90
             THEN 1 ELSE 0 END) AS GRADE_B,

    SUM(CASE WHEN e.SCORE >= 70 AND e.SCORE < 80
             THEN 1 ELSE 0 END) AS GRADE_C,

    SUM(CASE WHEN e.SCORE >= 60 AND e.SCORE < 70
             THEN 1 ELSE 0 END) AS GRADE_D,

    SUM(CASE WHEN e.SCORE < 60
             THEN 1 ELSE 0 END) AS GRADE_F,

    SUM(CASE WHEN e.ENROLLMENT_ID IS NOT NULL
                  AND e.SCORE IS NULL
             THEN 1 ELSE 0 END) AS UNGRADED

FROM COURSES c
LEFT JOIN ENROLLMENTS e
    ON c.COURSE_ID = e.COURSE_ID
WHERE c.DEPARTMENT = 'Computer Science'
GROUP BY c.COURSE_CODE
ORDER BY c.COURSE_CODE;

-- ============================================================
-- BASELINE QUERY 3: CURRENT STANDALONE OBJECTS
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;
