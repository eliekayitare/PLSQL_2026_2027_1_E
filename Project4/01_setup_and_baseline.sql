-- ===========================================================
-- Script  : 01_setup_and_baseline.sql   (Phase 0)
-- Purpose : creates REGISTRAR_LOG + sequences, then runs the
--           three baseline SQL queries (snapshot BEFORE the module)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- Run as  : user LECTURER in XEPDB1 (SQL Developer: F5 = Run Script)
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ---------- 0.1 The log table and its sequence ----------
-- Re-runnable: drop the objects first if they already exist.
BEGIN
  FOR o IN (SELECT 'DROP TABLE registrar_log PURGE' AS stmt FROM user_tables
             WHERE table_name = 'REGISTRAR_LOG'
            UNION ALL
            SELECT 'DROP SEQUENCE registrar_log_seq' FROM user_sequences
             WHERE sequence_name = 'REGISTRAR_LOG_SEQ')
  LOOP
    EXECUTE IMMEDIATE o.stmt;
  END LOOP;
END;
/

CREATE TABLE registrar_log (
  log_id      NUMBER          CONSTRAINT pk_registrar_log PRIMARY KEY,
  action      VARCHAR2(30)    NOT NULL
              CONSTRAINT ck_registrar_log_action
              CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE',
                                'SCORE_REJECTED','GPA_UPDATE')),
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30)    DEFAULT USER,
  logged_at   DATE            DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- The procedures need ENROLLMENT_SEQ. The official lab script creates it;
-- my own lab dataset did not, so it is created here only when missing,
-- starting after the highest existing enrollment_id.
DECLARE
  v_exists NUMBER;
  v_start  NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_exists
    FROM user_sequences WHERE sequence_name = 'ENROLLMENT_SEQ';
  IF v_exists = 0 THEN
    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_start FROM enrollments;
    EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_seq START WITH ' || v_start
                      || ' INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ created, starts at ' || v_start);
  ELSE
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT_SEQ already exists - left unchanged');
  END IF;
END;
/

-- ---------- 0.2 SQL baseline ----------
PROMPT === Baseline 1: capacity overview (Active enrollments only) ===
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                     AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                    AS seats_left,
       ROUND(100 * COUNT(e.enrollment_id) / c.max_students, 1)    AS fill_rate_pct
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
 ORDER BY fill_rate_pct DESC, c.course_code;

PROMPT === Baseline 2: stored GPA differs by more than 0.5 from the R7 GPA ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa                              AS stored_gpa,
       g.r7_gpa
  FROM students s
  JOIN (SELECT student_id,
               LEAST(4, ROUND(AVG(score) / 25, 2)) AS r7_gpa
          FROM enrollments
         WHERE score IS NOT NULL
         GROUP BY student_id) g
    ON g.student_id = s.student_id
 WHERE ABS(s.gpa - g.r7_gpa) > 0.5
 ORDER BY s.student_id;

PROMPT === Baseline 3: students waiting for grades (EXISTS, no join) ===
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*) FROM enrollments e2
         WHERE e2.student_id = s.student_id
           AND e2.score IS NULL)          AS ungraded_courses
  FROM students s
 WHERE EXISTS (SELECT 1 FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NULL)
 ORDER BY ungraded_courses DESC, s.student_id;
