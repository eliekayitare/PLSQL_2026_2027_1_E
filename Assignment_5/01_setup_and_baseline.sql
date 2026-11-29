-- =====================================================================
-- INSY 8311 - Assignment 5 - Phase 0
-- Script  : 01_setup_and_baseline.sql
-- Purpose : make sure REGISTRAR_LOG exists (keep it if it does) and take
--           the SQL baseline that the packages are compared with later
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1  Log table + sequence: created ONLY when missing, so the script
--      works with or without the Assignment 4 objects (nothing is dropped,
--      existing log rows are kept).
-- ---------------------------------------------------------------------
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count
  FROM   user_tables
  WHERE  table_name = 'REGISTRAR_LOG';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE registrar_log (
        log_id     NUMBER         CONSTRAINT pk_registrar_log PRIMARY KEY,
        action     VARCHAR2(30)   NOT NULL,
        student_id NUMBER,
        course_id  NUMBER,
        details    VARCHAR2(400),
        logged_by  VARCHAR2(30)   DEFAULT USER,
        logged_at  DATE           DEFAULT SYSDATE,
        CONSTRAINT ck_registrar_log_action CHECK
          (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
      )]';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists: kept as it is.');
  END IF;

  SELECT COUNT(*) INTO v_count
  FROM   user_sequences
  WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists: kept as it is.');
  END IF;
END;
/

-- Proof that the table and sequence exist
DESC registrar_log

SELECT sequence_name, min_value, increment_by, last_number
FROM   user_sequences
WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

-- The semester(s) stored in COURSES (registrar_pkg reads the current one
-- in its initialization section, Phase 3.4)
SELECT DISTINCT semester FROM courses ORDER BY semester;

-- ---------------------------------------------------------------------
-- 0.2  SQL baseline - three plain queries (keep the output!)
-- ---------------------------------------------------------------------

-- Query 1: Tuition baseline, students 1001-1010 (0 for no enrollments)
--          Rate: RWF 150,000 per credit, Active enrollments only (R10)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name        AS student_name,
       COUNT(e.enrollment_id)                    AS active_enrollments,
       NVL(SUM(c.credits), 0)                    AS total_credits,
       NVL(SUM(c.credits), 0) * 150000           AS tuition_rwf
FROM   students s
       LEFT JOIN enrollments e
              ON e.student_id = s.student_id
             AND e.status     = 'Active'
       LEFT JOIN courses c
              ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
GROUP  BY s.student_id, s.first_name, s.last_name
ORDER  BY s.student_id;

-- Query 2: Grade distribution of the Computer Science courses (R6).
--          Grades are calculated from the score with CASE, not read from
--          the stored grade column.
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90                    THEN 1 END) AS a_count,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90   THEN 1 END) AS b_count,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80   THEN 1 END) AS c_count,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70   THEN 1 END) AS d_count,
       COUNT(CASE WHEN e.score <  60                    THEN 1 END) AS f_count,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                   AND e.score IS NULL                  THEN 1 END) AS ungraded
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
WHERE  c.department = 'Computer Science'
GROUP  BY c.course_id, c.course_code
ORDER  BY c.course_code;

-- Query 3: Current objects = the standalone functions and procedures of
--          Assignment 4 that the packages will replace
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;
