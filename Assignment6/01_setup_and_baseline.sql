-- ===========================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Phase   : 0 - Setup and SQL baseline
-- Purpose : create ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ, then
--           measure how clean the data is before any trigger exists
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN student_name  FORMAT A22
COLUMN course_code   FORMAT A10
COLUMN stored_grade  FORMAT A12
COLUMN correct_grade FORMAT A13
COLUMN first_name    FORMAT A15
COLUMN last_name     FORMAT A15
COLUMN email         FORMAT A35

PROMPT ===== 0.1 ENROLLMENT_AUDIT table and sequence =====

DECLARE
    v_count NUMBER;

    FUNCTION col_type(p_column IN VARCHAR2) RETURN VARCHAR2 IS
        v_type      user_tab_columns.data_type%TYPE;
        v_precision user_tab_columns.data_precision%TYPE;
        v_scale     user_tab_columns.data_scale%TYPE;
        v_length    user_tab_columns.char_length%TYPE;
        v_used      user_tab_columns.char_used%TYPE;
    BEGIN
        SELECT data_type, data_precision, data_scale, char_length, char_used
        INTO   v_type, v_precision, v_scale, v_length, v_used
        FROM   user_tab_columns
        WHERE  table_name  = 'ENROLLMENTS'
        AND    column_name = p_column;

        RETURN CASE
                   WHEN v_type = 'NUMBER' AND v_precision IS NULL AND v_scale = 0 THEN 'NUMBER(*,0)'
                   WHEN v_type = 'NUMBER' AND v_precision IS NULL THEN 'NUMBER'
                   WHEN v_type = 'NUMBER' THEN 'NUMBER(' || v_precision || ',' || NVL(v_scale, 0) || ')'
                   WHEN v_type IN ('VARCHAR2', 'CHAR') THEN
                        v_type || '(' || v_length || CASE v_used WHEN 'C' THEN ' CHAR' ELSE ' BYTE' END || ')'
                   ELSE v_type
               END;
    END col_type;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TABLE enrollment_audit ('
            || ' audit_id      NUMBER CONSTRAINT enrollment_audit_pk PRIMARY KEY,'
            || ' enrollment_id ' || col_type('ENROLLMENT_ID') || ','
            || ' student_id    ' || col_type('STUDENT_ID')    || ','
            || ' course_id     ' || col_type('COURSE_ID')     || ','
            || ' action        CHAR(1) NOT NULL CONSTRAINT enrollment_audit_action_ck'
            || '               CHECK (action IN (''I'', ''U'', ''D'')),'
            || ' old_status    ' || col_type('STATUS') || ','
            || ' new_status    ' || col_type('STATUS') || ','
            || ' old_score     ' || col_type('SCORE')  || ','
            || ' new_score     ' || col_type('SCORE')  || ','
            || ' old_grade     ' || col_type('GRADE')  || ','
            || ' new_grade     ' || col_type('GRADE')  || ','
            || ' changed_by    VARCHAR2(30) DEFAULT USER,'
            || ' changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP)';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept.');
    END IF;
END;
/

DESC enrollment_audit

PROMPT ===== 0.2a Grade mismatches (stored grade is not the grade R5 gives) =====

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
AND    NVL(e.grade, '-') <> CASE
                                WHEN e.score >= 90 THEN 'A'
                                WHEN e.score >= 80 THEN 'B'
                                WHEN e.score >= 70 THEN 'C'
                                WHEN e.score >= 60 THEN 'D'
                                ELSE 'F'
                            END
ORDER BY e.enrollment_id;

PROMPT ===== 0.2b Capacity check (more Active enrollments than max_students) =====

SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;

PROMPT ===== 0.2c Formatting check (email not lower case, names not proper case) =====

SELECT student_id, first_name, last_name, email
FROM   students
WHERE  email      <> LOWER(email)
OR     first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
ORDER BY student_id;