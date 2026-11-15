-- ===========================================
-- Phase 0: Setup and SQL Baseline
-- Author : Marwan Essameldin Said | ID: 28860
-- ===========================================
SET SERVEROUTPUT ON;

-- 0.1 Log table and sequence (drops are wrapped so the script runs on a clean DB)
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL
               CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')),
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE
);

-- 0.2 Query 1: Capacity overview (courses with no enrollments still appear)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       NVL(e.active_count, 0)                                   AS active_enrollments,
       c.max_students - NVL(e.active_count, 0)                  AS seats_left,
       ROUND(NVL(e.active_count, 0) * 100 / c.max_students, 1)  AS fill_rate_pct
FROM   courses c
LEFT JOIN (SELECT course_id, COUNT(*) AS active_count
           FROM   enrollments
           WHERE  status = 'Active'
           GROUP BY course_id) e
       ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;

-- 0.2 Query 2: GPA check (stored GPA vs the GPA rule R7 would give)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       LEAST(ROUND(calc.avg_score / 25, 2), 4.00) AS calculated_gpa
FROM   students s
JOIN  (SELECT student_id, ROUND(AVG(score), 2) AS avg_score
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP BY student_id) calc
       ON s.student_id = calc.student_id
WHERE  ABS(s.gpa - LEAST(ROUND(calc.avg_score / 25, 2), 4.00)) > 0.5;

-- 0.2 Query 3: Waiting for grades (EXISTS + subquery, no join)
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*) FROM enrollments e2
        WHERE  e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1 FROM enrollments e
               WHERE  e.student_id = s.student_id AND e.score IS NULL)
ORDER BY s.student_id;