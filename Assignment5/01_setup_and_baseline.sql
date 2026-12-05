-- ===========================================================
-- Script : 01_setup_and_baseline.sql (Phase 0)
-- Purpose: keeps or creates REGISTRAR_LOG + sequences, then runs
--          the three baseline queries
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------- 0.1 Log table: create only when missing ----------
DECLARE
  v_count NUMBER;
  v_start NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables
   WHERE table_name = 'REGISTRAR_LOG';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE registrar_log (
        log_id     NUMBER CONSTRAINT pk_registrar_log PRIMARY KEY,
        action     VARCHAR2(30) NOT NULL
                   CONSTRAINT ck_registrar_log_action
                   CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE',
                                     'SCORE_REJECTED','GPA_UPDATE')),
        student_id NUMBER,
        course_id  NUMBER,
        details    VARCHAR2(400),
        logged_by  VARCHAR2(30) DEFAULT USER,
        logged_at  DATE DEFAULT SYSDATE)]';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences
   WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences
   WHERE sequence_name = 'ENROLLMENT_SEQ';
  IF v_count = 0 THEN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_start FROM enrollments;
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_seq START WITH '
                      || v_start || ' NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ created, starts at ' || v_start);
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ already exists - kept');
  END IF;
END;
/

-- ---------- 0.2 Baselines ----------
PROMPT === Baseline 1: tuition for students 1001-1010 ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       COUNT(e.enrollment_id)             AS active_enrollments,
       NVL(SUM(c.credits), 0)             AS total_credits,
       NVL(SUM(c.credits), 0) * 150000    AS tuition
  FROM students s
  LEFT JOIN enrollments e ON e.student_id = s.student_id
                         AND e.status = 'Active'
  LEFT JOIN courses c     ON c.course_id = e.course_id
 WHERE s.student_id BETWEEN 1001 AND 1010
 GROUP BY s.student_id, s.first_name, s.last_name
 ORDER BY s.student_id;

PROMPT === Baseline 2: Computer Science grade distribution (R6, from score) ===
SELECT c.course_code,
       COUNT(CASE WHEN e.score >= 90 THEN 1 END)                  AS a_count,
       COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS b_count,
       COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS c_count,
       COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS d_count,
       COUNT(CASE WHEN e.score < 60 THEN 1 END)                   AS f_count,
       COUNT(CASE WHEN e.enrollment_id IS NOT NULL
                   AND e.score IS NULL THEN 1 END)                AS ungraded
  FROM courses c
  LEFT JOIN enrollments e ON e.course_id = c.course_id
 WHERE c.department = 'Computer Science'
 GROUP BY c.course_code
 ORDER BY c.course_code;

PROMPT === Baseline 3: current standalone functions and procedures ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;