-- ===========================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : Phase 0 - ENROLLMENT_AUDIT table, sequence and SQL baseline
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

DECLARE
  v_count NUMBER;

  FUNCTION col_type(p_column IN VARCHAR2) RETURN VARCHAR2 IS
    v_type user_tab_columns.data_type%TYPE;
    v_len  user_tab_columns.data_length%TYPE;
    v_prec user_tab_columns.data_precision%TYPE;
    v_scale user_tab_columns.data_scale%TYPE;
  BEGIN
    SELECT data_type, data_length, data_precision, data_scale
    INTO v_type, v_len, v_prec, v_scale
    FROM user_tab_columns
    WHERE table_name = 'ENROLLMENTS' AND column_name = p_column;

    RETURN CASE
             WHEN v_type IN ('VARCHAR2', 'CHAR') THEN v_type || '(' || v_len || ')'
             WHEN v_type = 'NUMBER' AND v_prec IS NOT NULL THEN 'NUMBER(' || v_prec || ',' || NVL(v_scale, 0) || ')'
             ELSE v_type
           END;
  END col_type;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE
      'CREATE TABLE enrollment_audit (' ||
      '  audit_id      NUMBER PRIMARY KEY,' ||
      '  enrollment_id ' || col_type('ENROLLMENT_ID') || ',' ||
      '  student_id    ' || col_type('STUDENT_ID') || ',' ||
      '  course_id     ' || col_type('COURSE_ID') || ',' ||
      '  action        CHAR(1) NOT NULL CONSTRAINT chk_enr_audit_action CHECK (action IN (''I'',''U'',''D'')),' ||
      '  old_status    ' || col_type('STATUS') || ',' ||
      '  new_status    ' || col_type('STATUS') || ',' ||
      '  old_score     ' || col_type('SCORE') || ',' ||
      '  new_score     ' || col_type('SCORE') || ',' ||
      '  old_grade     ' || col_type('GRADE') || ',' ||
      '  new_grade     ' || col_type('GRADE') || ',' ||
      '  changed_by    VARCHAR2(30) DEFAULT USER,' ||
      '  changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP' ||
      ')';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept');
  END IF;

  SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept');
  END IF;
END;
/

SELECT column_name, data_type, data_length, data_precision, data_scale, nullable
FROM user_tab_columns
WHERE table_name = 'ENROLLMENT_AUDIT'
ORDER BY column_id;

PROMPT ===== Baseline 1: Grade mismatches =====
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
  AND NVL(e.grade, '-') <> CASE
                             WHEN e.score >= 90 THEN 'A'
                             WHEN e.score >= 80 THEN 'B'
                             WHEN e.score >= 70 THEN 'C'
                             WHEN e.score >= 60 THEN 'D'
                             ELSE 'F'
                           END
ORDER BY e.enrollment_id;

PROMPT ===== Baseline 2: Courses over capacity =====
SELECT c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;

PROMPT ===== Baseline 3: Formatting problems in STUDENTS =====
SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;
