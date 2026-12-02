-- =====================================================================
-- FILE   : 01_setup_and_baseline.sql
-- PHASE  : 0 - Setup and SQL Baseline (10 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Prepares REGISTRAR_LOG (if missing) and runs three SQL baseline
-- queries used later to verify package results.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON
SET VERIFY OFF

PROMPT ==========================================================
PROMPT  PHASE 0.1 : REGISTRAR_LOG table + sequence (create if missing)
PROMPT ==========================================================

-- Create REGISTRAR_LOG only if it does not already exist (idempotent)
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM   user_tables
    WHERE  table_name = 'REGISTRAR_LOG';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id      NUMBER        PRIMARY KEY,
                action      VARCHAR2(30)  NOT NULL
                            CHECK (action IN (''ENROLL'',''ENROLL_REJECTED'',
                                              ''SCORE'',''SCORE_REJECTED'',
                                              ''GPA_UPDATE'')),
                student_id  NUMBER,
                course_id   NUMBER,
                details     VARCHAR2(400),
                logged_by   VARCHAR2(30)  DEFAULT USER,
                logged_at   DATE          DEFAULT SYSDATE
            )';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM   user_sequences
    WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;
END;
/

PROMPT ==========================================================
PROMPT  PHASE 0.2 (a) : Tuition baseline for students 1001-1010
PROMPT ==========================================================

COLUMN student_id   FORMAT 9999
COLUMN full_name    FORMAT A30
COLUMN active_enr   FORMAT 999
COLUMN total_credits FORMAT 9999
COLUMN tuition      FORMAT 999,999,999

SELECT s.student_id,
       s.first_name || ' ' || s.last_name              AS full_name,
       NVL(COUNT(CASE WHEN e.status = 'Active' THEN 1 END), 0) AS active_enr,
       NVL(SUM (CASE WHEN e.status = 'Active' THEN c.credits END), 0) AS total_credits,
       NVL(SUM (CASE WHEN e.status = 'Active' THEN c.credits END), 0) * 150000 AS tuition
FROM   students   s
LEFT JOIN enrollments e ON e.student_id = s.student_id
LEFT JOIN courses     c ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

PROMPT ==========================================================
PROMPT  PHASE 0.2 (b) : Grade distribution for Computer Science
PROMPT ==========================================================

COLUMN course_code FORMAT A10
COLUMN A_cnt FORMAT 999
COLUMN B_cnt FORMAT 999
COLUMN C_cnt FORMAT 999
COLUMN D_cnt FORMAT 999
COLUMN F_cnt FORMAT 999
COLUMN Ungraded FORMAT 999

-- COURSES.DEPARTMENT is a VARCHAR2 column holding the department name
-- directly (no FK to DEPARTMENTS is needed in this schema).
SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90                    THEN 1 ELSE 0 END) AS A_cnt,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90   THEN 1 ELSE 0 END) AS B_cnt,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80   THEN 1 ELSE 0 END) AS C_cnt,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70   THEN 1 ELSE 0 END) AS D_cnt,
       SUM(CASE WHEN e.score <  60                    THEN 1 ELSE 0 END) AS F_cnt,
       SUM(CASE WHEN e.score IS NULL                  THEN 1 ELSE 0 END) AS Ungraded
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

PROMPT ==========================================================
PROMPT  PHASE 0.2 (c) : Current standalone FUNCTIONs / PROCEDUREs
PROMPT ==========================================================

COLUMN object_name FORMAT A30
COLUMN object_type FORMAT A12
COLUMN status      FORMAT A10

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE')
ORDER BY object_type, object_name;

PROMPT ==========================================================
PROMPT  Phase 0 complete.  Keep the three outputs - you will compare
PROMPT  them with the package results in Phase 4 and Phase 5.
PROMPT ==========================================================
