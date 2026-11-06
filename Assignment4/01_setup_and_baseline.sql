-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4 : The AUCA Registrar Module
-- Script      : 01_setup_and_baseline.sql  (Phase 0)
-- Author      : Keza Uluat Kendra | ID: 29083
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- ---------------------------------------------------------------------
-- 0.1 The log table
-- ---------------------------------------------------------------------
CREATE TABLE registrar_log (
    log_id      NUMBER          CONSTRAINT registrar_log_pk PRIMARY KEY,
    action      VARCHAR2(30)    NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)    DEFAULT USER,
    logged_at   DATE            DEFAULT SYSDATE,
    CONSTRAINT registrar_log_action_ck
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                          'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- ---------------------------------------------------------------------
-- 0.2 SQL baseline
-- ---------------------------------------------------------------------

-- Capacity overview
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100
             / NULLIF(c.max_students, 0), 1)                    AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON  e.course_id = c.course_id
       AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC NULLS LAST, c.course_code;

-- GPA check (stored GPA vs. GPA from rule R7, difference > 0.5)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name                       AS student_name,
       s.gpa                                                    AS stored_gpa,
       LEAST(ROUND(ROUND(AVG(e.score), 2) / 25, 2), 4)          AS r7_gpa
FROM   students s
JOIN   enrollments e
       ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(NVL(s.gpa, 0) - LEAST(ROUND(ROUND(AVG(e.score), 2) / 25, 2), 4)) > 0.5
ORDER BY s.student_id;

-- Waiting for grades (subquery / EXISTS, no join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name                       AS student_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)                                 AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER BY ungraded_courses DESC, s.student_id;
