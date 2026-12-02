-- =====================================================================
-- INSY 8311 - Assignment 6 - Phase 0
-- Script  : 01_setup_and_baseline.sql
-- Purpose : create ENROLLMENT_AUDIT + ENROLLMENT_AUDIT_SEQ (R7) and take
--           the SQL baseline BEFORE any trigger exists
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------------------------------------------------------------------
-- 0.1  Audit table + sequence
--      Re-runnable: the old audit table and sequence are dropped first
--      (the audit table is rebuilt empty, which the Go-Live test needs).
--      The data types of old_/new_ status, score and grade are READ from
--      USER_TAB_COLUMNS, so they are always "the same as in ENROLLMENTS".
-- ---------------------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit PURGE';
EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION WHEN OTHERS THEN NULL; END;
/

DECLARE
  -- returns the datatype text of a column of ENROLLMENTS, e.g. VARCHAR2(20)
  FUNCTION col_type (p_column IN VARCHAR2) RETURN VARCHAR2 IS
    v_type user_tab_columns.data_type%TYPE;
    v_len  user_tab_columns.char_length%TYPE;
    v_prec user_tab_columns.data_precision%TYPE;
    v_scl  user_tab_columns.data_scale%TYPE;
  BEGIN
    SELECT data_type, char_length, data_precision, data_scale
    INTO   v_type, v_len, v_prec, v_scl
    FROM   user_tab_columns
    WHERE  table_name  = 'ENROLLMENTS'
    AND    column_name = UPPER(p_column);

    RETURN CASE
             WHEN v_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR')
               THEN v_type || '(' || v_len || ')'
             WHEN v_type = 'NUMBER' AND v_prec IS NOT NULL
               THEN 'NUMBER(' || v_prec || ',' || NVL(v_scl, 0) || ')'
             ELSE v_type
           END;
  END col_type;
BEGIN
  EXECUTE IMMEDIATE
    'CREATE TABLE enrollment_audit ('
    || ' audit_id      NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,'
    || ' enrollment_id ' || col_type('enrollment_id') || ','
    || ' student_id    ' || col_type('student_id')    || ','
    || ' course_id     ' || col_type('course_id')     || ','
    || ' action        CHAR(1) NOT NULL,'
    || ' old_status    ' || col_type('status') || ','
    || ' new_status    ' || col_type('status') || ','
    || ' old_score     ' || col_type('score')  || ','
    || ' new_score     ' || col_type('score')  || ','
    || ' old_grade     ' || col_type('grade')  || ','
    || ' new_grade     ' || col_type('grade')  || ','
    || ' changed_by    VARCHAR2(30) DEFAULT USER,'
    || ' changed_at    TIMESTAMP    DEFAULT SYSTIMESTAMP,'
    || ' CONSTRAINT ck_enrollment_audit_action CHECK (action IN (''I'', ''U'', ''D'')))';
  DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
END;
/

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- Proof that the table and the sequence exist
DESC enrollment_audit

SELECT sequence_name, min_value, increment_by, last_number
FROM   user_sequences
WHERE  sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- primary key (P) and CHECK on action (C)
SELECT constraint_name, constraint_type, status
FROM   user_constraints
WHERE  table_name = 'ENROLLMENT_AUDIT'
ORDER  BY constraint_type;

-- ---------------------------------------------------------------------
-- 0.2  SQL baseline - three plain queries 
-- ---------------------------------------------------------------------

-- Query 1: Grade mismatches.
--   Every graded enrollment whose stored grade is not the grade that R5
--   gives for its score (a graded row with a NULL grade is a mismatch too).
SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name  AS student_name,
       c.course_code,
       e.score,
       e.grade                              AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END                                  AS correct_grade
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '#') <> CASE
                              WHEN e.score >= 90 THEN 'A'
                              WHEN e.score >= 80 THEN 'B'
                              WHEN e.score >= 70 THEN 'C'
                              WHEN e.score >= 60 THEN 'D'
                              ELSE 'F'
                            END
ORDER  BY e.enrollment_id;

-- Query 2: Capacity check.
--   Courses with more Active enrollments than max_students.
SELECT c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
       JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_code;

-- Query 3: Formatting check.
--   Students whose e-mail is not in lower case, or whose first or last
--   name is not in proper case.
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.email
FROM   students s
WHERE  s.email      <> LOWER(s.email)
OR     s.first_name <> INITCAP(s.first_name)
OR     s.last_name  <> INITCAP(s.last_name)
ORDER  BY s.student_id;

-- Row counts of the three queries 
SELECT (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.score IS NOT NULL
        AND    NVL(e.grade, '#') <> CASE
                                      WHEN e.score >= 90 THEN 'A'
                                      WHEN e.score >= 80 THEN 'B'
                                      WHEN e.score >= 70 THEN 'C'
                                      WHEN e.score >= 60 THEN 'D'
                                      ELSE 'F'
                                    END)                    AS q1_grade_mismatches,
       (SELECT COUNT(*)
        FROM   (SELECT c.course_id
                FROM   courses c
                       JOIN enrollments e
                         ON e.course_id = c.course_id
                        AND e.status    = 'Active'
                GROUP  BY c.course_id, c.max_students
                HAVING COUNT(e.enrollment_id) > c.max_students)) AS q2_over_capacity,
       (SELECT COUNT(*)
        FROM   students s
        WHERE  s.email      <> LOWER(s.email)
        OR     s.first_name <> INITCAP(s.first_name)
        OR     s.last_name  <> INITCAP(s.last_name))        AS q3_formatting
FROM   dual;

-- Size of the data the Go-Live test expects 
SELECT (SELECT COUNT(*) FROM enrollments) AS enrollments,
       (SELECT COUNT(*) FROM students)    AS students,
       (SELECT COUNT(*) FROM courses)     AS courses
FROM   dual;
