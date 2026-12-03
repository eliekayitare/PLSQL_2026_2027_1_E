SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;

    FUNCTION coltype(p_col IN VARCHAR2) RETURN VARCHAR2 IS
        v_dt    user_tab_columns.data_type%TYPE;
        v_len   user_tab_columns.char_length%TYPE;
        v_prec  user_tab_columns.data_precision%TYPE;
        v_scale user_tab_columns.data_scale%TYPE;
    BEGIN
        SELECT data_type, char_length, data_precision, data_scale
          INTO v_dt, v_len, v_prec, v_scale
          FROM user_tab_columns
         WHERE table_name  = 'ENROLLMENTS'
           AND column_name = UPPER(p_col);
        RETURN CASE
                   WHEN v_dt IN ('VARCHAR2', 'CHAR') THEN v_dt || '(' || v_len || ')'
                   WHEN v_dt = 'NUMBER' AND v_prec IS NOT NULL
                       THEN 'NUMBER(' || v_prec || CASE WHEN NVL(v_scale, 0) > 0 THEN ',' || v_scale END || ')'
                   ELSE v_dt
               END;
    END coltype;
BEGIN
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'ENROLLMENT_AUDIT';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TABLE enrollment_audit ('
            || 'audit_id NUMBER PRIMARY KEY, '
            || 'enrollment_id ' || coltype('enrollment_id') || ', '
            || 'student_id ' || coltype('student_id') || ', '
            || 'course_id ' || coltype('course_id') || ', '
            || 'action CHAR(1) CONSTRAINT ck_enrollment_audit_action CHECK (action IN (''I'', ''U'', ''D'')), '
            || 'old_status ' || coltype('status') || ', '
            || 'new_status ' || coltype('status') || ', '
            || 'old_score ' || coltype('score') || ', '
            || 'new_score ' || coltype('score') || ', '
            || 'old_grade ' || coltype('grade') || ', '
            || 'new_grade ' || coltype('grade') || ', '
            || 'changed_by VARCHAR2(30) DEFAULT USER, '
            || 'changed_at TIMESTAMP DEFAULT SYSTIMESTAMP)';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT already exists - kept');
    END IF;

    SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists - kept');
    END IF;
END;
/

SELECT column_name, data_type, data_length, data_precision, nullable, data_default
  FROM user_tab_columns
 WHERE table_name = 'ENROLLMENT_AUDIT'
 ORDER BY column_id;

SELECT constraint_name, constraint_type, search_condition_vc
  FROM user_constraints
 WHERE table_name = 'ENROLLMENT_AUDIT';

SELECT enrollment_id, student_name, course_code, score, stored_grade, correct_grade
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
          JOIN courses c  ON c.course_id  = e.course_id
         WHERE e.score IS NOT NULL)
 WHERE stored_grade IS NULL
    OR stored_grade <> correct_grade
 ORDER BY enrollment_id;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id
 WHERE e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
 ORDER BY c.course_id;

SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email      <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name)
 ORDER BY student_id;
