-- ============================================================
-- Assignment 4 (Project): The AUCA Registrar Module
-- Script  : 01_setup_and_baseline.sql   (Phase 0)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Author  : Samuella | ID: 28288
-- Run as  : lecturer user in XEPDB1
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN
      RAISE;
    END IF;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN
      RAISE;
    END IF;
END;
/

-- ------------------------------------------------------------
-- 0.1  The log table and its sequence
-- ------------------------------------------------------------
CREATE TABLE registrar_log (
  log_id      NUMBER,
  action      VARCHAR2(30)  NOT NULL,
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30)  DEFAULT USER,
  logged_at   DATE          DEFAULT SYSDATE,
  CONSTRAINT pk_registrar_log PRIMARY KEY (log_id),
  CONSTRAINT ck_registrar_log_action CHECK (
    action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
  )
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- ------------------------------------------------------------
-- 0.2  SQL baseline 
-- ------------------------------------------------------------

-- Baseline 1: Capacity overview 
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                              AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                             AS seats_left,
       ROUND(COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100, 1)  AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC NULLS LAST, c.course_code;

-- Baseline 2: GPA check
SELECT s.student_id,
       s.first_name || ' ' || s.last_name                           AS student_name,
       s.gpa                                                        AS stored_gpa,
       LEAST(ROUND(ROUND(AVG(e.score), 2) / 25, 2), 4)              AS r7_gpa,
       ABS(s.gpa - LEAST(ROUND(ROUND(AVG(e.score), 2) / 25, 2), 4)) AS difference
FROM   students s
       JOIN enrollments e
         ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(ROUND(AVG(e.score), 2) / 25, 2), 4)) > 0.5
ORDER  BY difference DESC, s.student_id;

-- Baseline 3: Waiting for grades
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e2
        WHERE  e2.student_id = s.student_id
        AND    e2.score IS NULL)           AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY ungraded_courses DESC, s.student_id;

