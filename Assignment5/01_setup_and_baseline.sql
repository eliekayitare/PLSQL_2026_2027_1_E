-- ============================================================================
-- File: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- 0.1 Ensure REGISTRAR_LOG_SEQ and REGISTRAR_LOG exist
DECLARE
    v_seq_cnt NUMBER := 0;
    v_tbl_cnt NUMBER := 0;
BEGIN
    SELECT COUNT(*)
      INTO v_seq_cnt
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE';
        DBMS_OUTPUT.PUT_LINE('Created sequence REGISTRAR_LOG_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists; keeping it.');
    END IF;

    SELECT COUNT(*)
      INTO v_tbl_cnt
      FROM user_tables
     WHERE table_name = 'REGISTRAR_LOG';

    IF v_tbl_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id     NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
                action     VARCHAR2(30)  NOT NULL
                           CONSTRAINT chk_reg_log_action
                           CHECK (action IN (
                               ''ENROLL'',
                               ''ENROLL_REJECTED'',
                               ''SCORE'',
                               ''SCORE_REJECTED'',
                               ''GPA_UPDATE''
                           )),
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(128) DEFAULT USER NOT NULL,
                logged_at  DATE          DEFAULT SYSDATE NOT NULL
            )';
        DBMS_OUTPUT.PUT_LINE('Created table REGISTRAR_LOG.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists; keeping it.');
    END IF;
END;
/

-- 0.2 (a) Tuition baseline for students 1001 to 1010
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id) AS active_enrollments,
       NVL(SUM(c.credits), 0) AS total_credits,
       NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
  FROM students s
  LEFT JOIN enrollments e
    ON e.student_id = s.student_id
   AND e.status = 'Active'
  LEFT JOIN courses c
    ON c.course_id = e.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

-- 0.2 (b) Grade distribution for Computer Science courses using CASE on score (R6)
SELECT c.course_code,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 90 THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score IS NOT NULL AND e.score < 60 THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
    ON e.course_id = c.course_id
 WHERE c.course_code LIKE 'CS%'
 GROUP BY c.course_code
 ORDER BY c.course_code;

-- 0.2 (c) Current standalone functions and procedures in schema
SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;