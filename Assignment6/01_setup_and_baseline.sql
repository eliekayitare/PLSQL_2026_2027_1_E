-- ====================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : Phase 0 - creates ENROLLMENT_AUDIT and
--           ENROLLMENT_AUDIT_SEQ, then runs the three
--           SQL baseline queries (grade mismatches,
--           capacity check, formatting check)
-- Author  : SEBATWARE Bonny | ID: 28321
-- ====================================================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;
-- ============================================================================
-- PHASE 0.1: ENROLLMENT_AUDIT table and ENROLLMENT_AUDIT_SEQ
-- Created only if they do not exist yet, so the script can be run again.
-- old_/new_ columns use the same data types as ENROLLMENTS:
--   status VARCHAR2(20), score NUMBER(5,2), grade VARCHAR2(2)
-- No foreign key to ENROLLMENTS: audit rows must survive a DELETE.
-- ============================================================================
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_count
      FROM user_tables
     WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1)       NOT NULL
                                            CONSTRAINT chk_enr_audit_action
                                            CHECK (action IN (''I'', ''U'', ''D'')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30)  DEFAULT USER,
                changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
            )';
        DBMS_OUTPUT.PUT_LINE('Created table ENROLLMENT_AUDIT.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT already exists - kept.');
    END IF;

    SELECT COUNT(*)
      INTO v_count
      FROM user_sequences
     WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE enrollment_audit_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE';
        DBMS_OUTPUT.PUT_LINE('Created sequence ENROLLMENT_AUDIT_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ already exists - kept.');
    END IF;
END;
/

-- Verify the new objects
SELECT column_name, data_type, data_length, data_precision, data_scale, nullable, data_default
  FROM user_tab_columns
 WHERE table_name = 'ENROLLMENT_AUDIT'
 ORDER BY column_id;

SELECT sequence_name, min_value, increment_by, last_number
  FROM user_sequences
 WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- ============================================================================
-- PHASE 0.2: SQL baseline (run BEFORE any trigger exists)
-- ============================================================================

-- Baseline 1: Grade mismatches
-- Every graded enrollment whose stored grade is not the grade R5 gives.
SELECT enrollment_id,
       student_name,
       course_code,
       score,
       stored_grade,
       correct_grade
  FROM (SELECT e.enrollment_id,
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
         WHERE e.score IS NOT NULL)
 WHERE stored_grade IS NULL
    OR stored_grade <> correct_grade
 ORDER BY enrollment_id;

-- Baseline 2: Capacity check
-- Every course with more Active enrollments than max_students.
-- (An empty result is a valid answer.)
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
  FROM courses c
  JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
 ORDER BY c.course_id;

-- Baseline 3: Formatting check
-- Every student whose e-mail is not lower case, or whose first or
-- last name is not trimmed and in proper case.
SELECT student_id,
       '[' || first_name || ']' AS first_name,
       '[' || last_name  || ']' AS last_name,
       email,
       CASE WHEN email      <> LOWER(email)              THEN 'EMAIL '      END ||
       CASE WHEN first_name <> INITCAP(TRIM(first_name)) THEN 'FIRST_NAME ' END ||
       CASE WHEN last_name  <> INITCAP(TRIM(last_name))  THEN 'LAST_NAME'   END AS problem
  FROM students
 WHERE email      <> LOWER(email)
    OR first_name <> INITCAP(TRIM(first_name))
    OR last_name  <> INITCAP(TRIM(last_name))
 ORDER BY student_id;
