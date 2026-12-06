-- ===========================================================
-- Script : 01_setup_and_baseline.sql (Project 6 - Phase 0)
-- Purpose: creates ENROLLMENT_AUDIT + sequence, then measures
--          data quality BEFORE any trigger exists
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------- 0.1 Audit table and sequence (create only if missing) ----------
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables
   WHERE table_name = 'ENROLLMENT_AUDIT';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE enrollment_audit (
        audit_id      NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,
        enrollment_id NUMBER(4),
        student_id    NUMBER(4),
        course_id     NUMBER(3),
        action        CHAR(1) NOT NULL
                      CONSTRAINT ck_enr_audit_action CHECK (action IN ('I','U','D')),
        old_status    VARCHAR2(20),
        new_status    VARCHAR2(20),
        old_score     NUMBER(5,2),
        new_score     NUMBER(5,2),
        old_grade     VARCHAR2(2),
        new_grade     VARCHAR2(2),
        changed_by    VARCHAR2(30) DEFAULT USER,
        changed_at    TIMESTAMP    DEFAULT SYSTIMESTAMP)]';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences
   WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept');
  END IF;
END;
/

COLUMN student_name  FORMAT A20
COLUMN course_code   FORMAT A10
COLUMN stored_grade  FORMAT A6
COLUMN correct_grade FORMAT A7
COLUMN first_name    FORMAT A15
COLUMN last_name     FORMAT A15
COLUMN email         FORMAT A35

-- ---------- 0.2 Baseline 1: grade mismatches (R5) ----------
PROMPT === Baseline 1: stored grade differs from the R5 grade ===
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
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.score IS NOT NULL
   AND NVL(e.grade, '-') <> CASE WHEN e.score >= 90 THEN 'A'
                                 WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C'
                                 WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F' END
 ORDER BY e.enrollment_id;

-- ---------- Baseline 2: over-capacity courses (R4) ----------
PROMPT === Baseline 2: courses with more Active enrollments than max_students ===
SELECT c.course_code, c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id
                    AND e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
 ORDER BY c.course_code;

-- ---------- Baseline 3: formatting problems (R1) ----------
PROMPT === Baseline 3: e-mail not lower case or names not in proper case ===
SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email      <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name)
 ORDER BY student_id;