-- ============================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Phase   : 0 (Setup and SQL baseline)
-- Purpose : Create ENROLLMENT_AUDIT + sequence,
--           then run the 3 baseline queries
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================

-- 0.1 Clean start (works on a fresh database without errors)
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit PURGE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN RAISE; END IF;
END;
/

-- 0.1 Audit table
CREATE TABLE enrollment_audit (
  audit_id       NUMBER        PRIMARY KEY,
  enrollment_id  NUMBER,
  student_id     NUMBER,
  course_id      NUMBER,
  action         CHAR(1)       CONSTRAINT chk_audit_action
                               CHECK (action IN ('I', 'U', 'D')),
  old_status     VARCHAR2(20),
  new_status     VARCHAR2(20),
  old_score      NUMBER(5,2),
  new_score      NUMBER(5,2),
  old_grade      VARCHAR2(2),
  new_grade      VARCHAR2(2),
  changed_by     VARCHAR2(30)  DEFAULT USER,
  changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1;

-- Check
DESC enrollment_audit

SELECT sequence_name, increment_by, last_number
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';








-- ============================================
-- 0.2 SQL BASELINE (before any trigger exists)
-- Run these again at the end of the project
-- ============================================

-- Baseline 1: Grade mismatches (rule R5)
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '?') <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END
ORDER BY e.enrollment_id;

-- Baseline 2: Capacity check (rule R4)
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_id;

-- Baseline 3: Formatting check (rule R1)
SELECT student_id, first_name, last_name, email
FROM students
WHERE email      <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
ORDER BY student_id;