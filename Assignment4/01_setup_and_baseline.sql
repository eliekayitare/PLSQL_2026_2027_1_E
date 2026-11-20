-- ############################################################
-- INSY 8311 - Assignment 4: The AUCA Registrar Module
-- Phase 0: Setup and SQL Baseline     (01_setup_and_baseline.sql)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- ############################################################

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1  The log table and its sequence
-- ============================================================

-- Make the script re-runnable: drop the old objects if they exist.
-- ORA-00942 = table does not exist, ORA-02289 = sequence does not exist.
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN
            RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2289 THEN
            RAISE;
        END IF;
END;
/

CREATE TABLE registrar_log (
    log_id     NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,
    action     VARCHAR2(30)  CONSTRAINT registrar_log_action_nn NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30)  DEFAULT USER,
    logged_at  DATE          DEFAULT SYSDATE,
    CONSTRAINT registrar_log_action_ck
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                          'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- Proof that the objects exist as required
DESCRIBE registrar_log;

SELECT constraint_name, constraint_type, search_condition
  FROM user_constraints
 WHERE table_name = 'REGISTRAR_LOG'
 ORDER BY constraint_name;

SELECT sequence_name, min_value, increment_by, last_number
  FROM user_sequences
 WHERE sequence_name = 'REGISTRAR_LOG_SEQ';


-- ============================================================
-- 0.2  SQL baseline (snapshot of the data before the module)
-- ============================================================

-- Row counts before anything is changed
SELECT (SELECT COUNT(*) FROM students)    AS students_rows,
       (SELECT COUNT(*) FROM courses)     AS courses_rows,
       (SELECT COUNT(*) FROM enrollments) AS enrollments_rows
  FROM dual;

-- ---------- Query 1: Capacity overview ----------
-- LEFT JOIN so that courses with no enrollments still appear.
-- The status filter is in the ON clause (not WHERE) for the same reason.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                  AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left,
       ROUND(COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100, 1)
                                               AS fill_rate_pct
  FROM courses c
  LEFT JOIN enrollments e
         ON e.course_id = c.course_id
        AND e.status    = 'Active'
 GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
 ORDER BY fill_rate_pct DESC, c.course_code;

-- ---------- Query 2: GPA check ----------
-- Rule R7: GPA = average graded score / 25, 2 decimals, never above 4.00.
-- Only students with at least one graded course have a calculated GPA.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name       AS student_name,
       s.gpa                                    AS stored_gpa,
       g.calculated_gpa,
       ROUND(ABS(s.gpa - g.calculated_gpa), 2)  AS difference
  FROM students s
  JOIN (SELECT student_id,
               LEAST(ROUND(ROUND(AVG(score), 2) / 25, 2), 4) AS calculated_gpa
          FROM enrollments
         WHERE score IS NOT NULL
         GROUP BY student_id) g
    ON g.student_id = s.student_id
 WHERE ABS(s.gpa - g.calculated_gpa) > 0.5
 ORDER BY difference DESC, s.student_id;

-- ---------- Query 3: Waiting for grades ----------
-- EXISTS and a scalar subquery, no join.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
          FROM enrollments e
         WHERE e.student_id = s.student_id
           AND e.score IS NULL)           AS ungraded_courses
  FROM students s
 WHERE EXISTS (SELECT 1
                 FROM enrollments e
                WHERE e.student_id = s.student_id
                  AND e.score IS NULL)
 ORDER BY ungraded_courses DESC, s.student_id;