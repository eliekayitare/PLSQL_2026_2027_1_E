-- ============================================================
-- PHASE 0: Setup and SQL baseline
-- Author : Keza Edwina | ID: 28073
-- ============================================================

-- ------------------------------------------------------------
--  The log table and its sequence
-- ------------------------------------------------------------
CREATE TABLE registrar_log (
    log_id      NUMBER         CONSTRAINT pk_registrar_log PRIMARY KEY,
    action      VARCHAR2(30)   NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)   DEFAULT USER,
    logged_at   DATE           DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_log_action
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                          'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1;

-- ------------------------------------------------------------
-- (6 pts) SQL baseline
-- ------------------------------------------------------------

-- Query 1: Capacity overview (courses with no enrollments still appear)
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                  AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)                 AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1) AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC;

-- Query 2: GPA check (stored GPA differs by more than 0.5 from the R7 GPA)
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.gpa AS stored_gpa,
       LEAST(ROUND(a.avg_score / 25, 2), 4) AS calculated_gpa
FROM   students s
       JOIN (SELECT student_id, ROUND(AVG(score), 2) AS avg_score
             FROM   enrollments
             WHERE  score IS NOT NULL
             GROUP  BY student_id) a
         ON a.student_id = s.student_id
WHERE  ABS(s.gpa - LEAST(ROUND(a.avg_score / 25, 2), 4)) > 0.5
ORDER  BY s.student_id;

-- Query 3: Waiting for grades (EXISTS and a scalar subquery, no join)
SELECT s.student_id,
       s.first_name,
       s.last_name,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY s.student_id;
