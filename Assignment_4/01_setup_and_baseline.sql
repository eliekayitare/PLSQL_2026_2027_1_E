-- =====================================================================
 
-- INSY 8311 - Assignment 4 - Phase 0
 -- 01_setup_and_baseline.sql  |
-- Author : SINGIZWA Benitha | ID: 27908

-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1  Log table + sequence (re-runnable: drops first if they exist)
-- ---------------------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION WHEN OTHERS THEN NULL; END;
/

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
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- Proof that the table and sequence exist
DESC registrar_log
SELECT sequence_name, min_value, increment_by
FROM   user_sequences
WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

-- ---------------------------------------------------------------------
-- 0.2  SQL baseline - three plain queries (keep the output!)
-- ---------------------------------------------------------------------

-- Query 1: Capacity overview (courses with no enrollments must appear)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1)  AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC;

-- Query 2: GPA check (stored GPA differs by more than 0.5 from rule R7)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name                       AS student_name,
       s.gpa                                                    AS stored_gpa,
       LEAST(ROUND(AVG(e.score) / 25, 2), 4)                    AS r7_gpa
FROM   students s
       JOIN enrollments e
         ON e.student_id = s.student_id
        AND e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5
ORDER  BY s.student_id;

-- Query 3: Waiting for grades (EXISTS + subquery, no join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name                       AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e2
        WHERE  e2.student_id = s.student_id
        AND    e2.score IS NULL)                                AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY ungraded_courses DESC, s.student_id;
