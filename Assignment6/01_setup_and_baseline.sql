-- ===========================================
-- Phase 0 : Setup and SQL baseline
-- Author  : Marwan Essameldin | ID: 28860
-- NOTE    : audit column types must match the ENROLLMENTS column types
--           (check the DESC output below).
-- The script can be re-run: the old audit table/sequence are dropped first.
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

COLUMN student_name       FORMAT A22
COLUMN course_code        FORMAT A10
COLUMN stored_grade       FORMAT A12
COLUMN correct_grade      FORMAT A13
COLUMN active_enrollments FORMAT 999
COLUMN first_name         FORMAT A15
COLUMN last_name          FORMAT A15
COLUMN email              FORMAT A30

PROMPT === DESC ENROLLMENTS ===
DESC enrollments

-- Clean re-run (ignore "does not exist" errors)
BEGIN EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- 0.1 Audit table + sequence
CREATE TABLE enrollment_audit (
  audit_id      NUMBER        PRIMARY KEY,
  enrollment_id NUMBER,
  student_id    NUMBER,
  course_id     NUMBER,
  action        CHAR(1)       CHECK (action IN ('I','U','D')),
  old_status    VARCHAR2(20),
  new_status    VARCHAR2(20),
  old_score     NUMBER(5,2),
  new_score     NUMBER(5,2),
  old_grade     VARCHAR2(2),
  new_grade     VARCHAR2(2),
  changed_by    VARCHAR2(30)  DEFAULT USER,
  changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

PROMPT === DESC ENROLLMENT_AUDIT ===
DESC enrollment_audit

-- 0.2 Baseline query 1: grade mismatches
PROMPT
PROMPT === Baseline 1: Grade mismatches ===
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade,'~') <> CASE WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F' END;

-- 0.2 Baseline query 2: capacity check (empty result is valid)
PROMPT
PROMPT === Baseline 2: Capacity check (empty = no course over capacity) ===
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- 0.2 Baseline query 3: formatting check
PROMPT
PROMPT === Baseline 3: Formatting check (empty = all data well formatted) ===
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name);