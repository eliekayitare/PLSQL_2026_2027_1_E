-- FILE setup_and_baseline.sql
-- Purpose : Phase 0 - log table, sequence and SQL baseline

SET SERVEROUTPUT ON
SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 100

-- -------------------------------------------
-- 0.1  REGISTRAR_LOG and REGISTRAR_LOG_SEQ (R8)
--      Created only when missing, so the script can run twice.
-- -------------------------------------------
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   user_tables
    WHERE  table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TABLE registrar_log ('
         || ' log_id     NUMBER PRIMARY KEY,'
         || ' action     VARCHAR2(30) NOT NULL'
         || '   CONSTRAINT reg_log_action_chk CHECK (action IN'
         || '   (''ENROLL'',''ENROLL_REJECTED'',''SCORE'','
         || '    ''SCORE_REJECTED'',''GPA_UPDATE'')),'
         || ' student_id NUMBER,'
         || ' course_id  NUMBER,'
         || ' details    VARCHAR2(400),'
         || ' logged_by  VARCHAR2(30) DEFAULT USER,'
         || ' logged_at  DATE DEFAULT SYSDATE)';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists - kept.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM   user_sequences
    WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists - kept.');
    END IF;
END;
/

-- -------------------------------------------
-- 0.2a  Capacity overview: every course, Active enrollments,
--       seats left and fill rate (courses with none still appear)
-- -------------------------------------------
COLUMN course_name FORMAT A28
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                         AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)        AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100
             / NULLIF(c.max_students, 0), 1)          AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON  e.course_id = c.course_id
       AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC, c.course_code;

-- -------------------------------------------
-- 0.2b  GPA check: stored GPA differs by more than 0.5 from the
--       R7 GPA (average graded score / 25, 2 decimals, max 4.00)
-- -------------------------------------------
COLUMN student FORMAT A18
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student,
       s.gpa                              AS stored_gpa,
       g.r7_gpa
FROM   students s
JOIN  (SELECT student_id,
              LEAST(ROUND(AVG(score) / 25, 2), 4) AS r7_gpa
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP  BY student_id) g
       ON g.student_id = s.student_id
WHERE  ABS(s.gpa - g.r7_gpa) > 0.5
ORDER  BY s.student_id;

-- -------------------------------------------
-- 0.2c  Waiting for grades: students with at least one enrollment
--       without a score (EXISTS and a scalar subquery, no join)
-- -------------------------------------------
-- -------------------------------------------
-- 0.2c  Waiting for grades: students with at least one enrollment
--       without a score (EXISTS and a scalar subquery, no join)
-- -------------------------------------------
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)           AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY s.student_id;

