--====================================================================
-- SCRIPT : 01_setup_and_baseline.sql
-- PURPOSE :Phase 0 setup(REGISTRAR_LOG & sequence)
--          and SQL baseline queries (tution,CS
--          grades, and existing standlone objects)
-- AUTHOR : SEBATWARE Bonny  ID: 28321)
---====================================================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 140;

-- ============================================================================
-- PHASE 0.1: Conditional setup of REGISTRAR_LOG and REGISTRAR_LOG_SEQ
-- ============================================================================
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
                log_id     NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
                action     VARCHAR2(30)  NOT NULL
                                         CONSTRAINT chk_reg_log_action CHECK (
                                             action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')
                                         ),
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(50)  DEFAULT USER,
                logged_at  DATE          DEFAULT SYSDATE
            )';
        DBMS_OUTPUT.PUT_LINE('Created table REGISTRAR_LOG.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists - kept.');
    END IF;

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
        DBMS_OUTPUT.PUT_LINE('Created sequence REGISTRAR_LOG_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;
END;
/

-- ============================================================================
-- PHASE 0.2: SQL Baseline Queries
-- ============================================================================
-- Tuition Calculation Baseline Query
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id)             AS active_enrollments,
       NVL(SUM(c.credits), 0)             AS total_credits,
       NVL(SUM(c.credits), 0) * 150000    AS tuition_rwf
  FROM students s
  LEFT JOIN enrollments e
    ON s.student_id = e.student_id
   AND e.status = 'Active'
  LEFT JOIN courses c
    ON e.course_id = c.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

-- Grade Distribution Baseline Query
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90                 THEN 1 END) AS grade_a,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
       COUNT(CASE WHEN e.score < 60                  THEN 1 END) AS grade_f,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                   AND e.score IS NULL               THEN 1 END) AS ungraded
  FROM courses c
  LEFT JOIN enrollments e
    ON c.course_id = e.course_id
 WHERE UPPER(c.department) IN ('COMPUTER SCIENCE', 'CS')
 GROUP BY c.course_code
 ORDER BY c.course_code;
-- To get the Queries for the existing standalone objects we can use the below query
SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Central constants for grade thresholds,
--           score rounding, GPA rules, tuition rate,
--           status values, and log actions (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min,
--           c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_score_min, c_score_max,
--           c_score_round_step, c_gpa_divisor,
--           c_gpa_max, c_min_gpa_500_level,
--           c_tuition_per_credit, c_status_active,
--           c_log_enroll, c_log_enroll_rejected,
--           c_log_score, c_log_score_rejected,
--           c_log_gpa_update
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================





