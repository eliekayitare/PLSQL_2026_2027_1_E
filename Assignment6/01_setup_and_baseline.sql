-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 0: Setup and SQL Baseline
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

-- ---------------------------------------------------------
-- 0.1  ENROLLMENT_AUDIT table and sequence
--      The column types are read from ENROLLMENTS, so they are
--      always "the same data types as in ENROLLMENTS".
-- ---------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit PURGE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;   -- ORA-00942: table does not exist
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2289 THEN RAISE; END IF;  -- ORA-02289: sequence does not exist
END;
/

DECLARE
    -- Build the data type text of an ENROLLMENTS column
    FUNCTION coltype(p_col IN VARCHAR2) RETURN VARCHAR2 IS
        v_type  user_tab_columns.data_type%TYPE;
        v_len   user_tab_columns.data_length%TYPE;
        v_prec  user_tab_columns.data_precision%TYPE;
        v_scale user_tab_columns.data_scale%TYPE;
    BEGIN
        SELECT data_type, data_length, data_precision, data_scale
        INTO   v_type, v_len, v_prec, v_scale
        FROM   user_tab_columns
        WHERE  table_name = 'ENROLLMENTS'
        AND    column_name = UPPER(p_col);

        IF v_type IN ('VARCHAR2', 'CHAR') THEN
            RETURN v_type || '(' || v_len || ')';
        ELSIF v_type = 'NUMBER' AND v_prec IS NOT NULL THEN
            RETURN 'NUMBER(' || v_prec || ',' || NVL(v_scale, 0) || ')';
        ELSE
            RETURN v_type;
        END IF;
    END coltype;
BEGIN
    EXECUTE IMMEDIATE
        'CREATE TABLE enrollment_audit (' ||
        ' audit_id      NUMBER CONSTRAINT pk_enrollment_audit PRIMARY KEY,' ||
        ' enrollment_id ' || coltype('enrollment_id') || ',' ||
        ' student_id    ' || coltype('student_id')    || ',' ||
        ' course_id     ' || coltype('course_id')     || ',' ||
        ' action        CHAR(1) CONSTRAINT chk_audit_action CHECK (action IN (''I'',''U'',''D'')),' ||
        ' old_status    ' || coltype('status') || ',' ||
        ' new_status    ' || coltype('status') || ',' ||
        ' old_score     ' || coltype('score')  || ',' ||
        ' new_score     ' || coltype('score')  || ',' ||
        ' old_grade     ' || coltype('grade')  || ',' ||
        ' new_grade     ' || coltype('grade')  || ',' ||
        ' changed_by    VARCHAR2(30) DEFAULT USER,' ||
        ' changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP)';

    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
END;
/

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

DESC enrollment_audit

-- ---------------------------------------------------------
-- 0.2  SQL baseline (run again in 07_trigger_management.sql)
-- ---------------------------------------------------------

-- Baseline query 1: grade mismatches
SELECT *
FROM (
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
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    JOIN   courses  c ON c.course_id  = e.course_id
    WHERE  e.score IS NOT NULL
)
WHERE stored_grade IS NULL OR stored_grade <> correct_grade
ORDER BY enrollment_id;

-- Baseline query 2: capacity check (an empty result is a valid answer)
SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Baseline query 3: formatting check
SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
   OR  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER BY student_id;

-- =========================================================
-- END OF PHASE 0
-- =========================================================
