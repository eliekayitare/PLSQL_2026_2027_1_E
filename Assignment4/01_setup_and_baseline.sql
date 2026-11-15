
SET SERVEROUTPUT ON

--PHASE O : Setup and SQL Baseline
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log';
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

CREATE TABLE registrar_log (
  log_id      NUMBER
              CONSTRAINT pk_registrar_log PRIMARY KEY,
  action      VARCHAR2(30) NOT NULL
              CONSTRAINT ck_registrar_log_action
              CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
                                
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30) DEFAULT USER,
  logged_at   DATE         DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;



-- Query 1: Capacity overview, LEFT JOIN keeps courses with no enrollments; the 'Active' filter
-- is in the ON clause so those courses are not lost.

SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.student_id)                                   AS active_enrollments,
       c.max_students - COUNT(e.student_id)                  AS seats_left,
       ROUND(COUNT(e.student_id) / NULLIF(c.max_students, 0) * 100, 1)
                                                             AS fill_rate_pct
FROM   courses c
       LEFT JOIN enrollments e
              ON  e.course_id = c.course_id
              AND e.status    = 'Active'
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC NULLS LAST;

-- Query 2: GPA check (stored GPA vs GPA by rule R7, difference > 0.5)
-- R7: average of graded scores / 25, 2 decimals, never above 4.00

SELECT s.student_id,
       s.gpa                              AS stored_gpa,
       calc.calculated_gpa,
       ABS(NVL(s.gpa, 0) - calc.calculated_gpa) AS difference
FROM   students s
       JOIN (SELECT student_id,
                    LEAST(ROUND(AVG(score) / 25, 2), 4) AS calculated_gpa
             FROM   enrollments
             WHERE  score IS NOT NULL
             GROUP  BY student_id) calc
         ON calc.student_id = s.student_id
WHERE  ABS(NVL(s.gpa, 0) - calc.calculated_gpa) > 0.5
ORDER  BY difference DESC;

-- Query 3: Waiting for grades (subquery / EXISTS, no join)

SELECT s.student_id,
       (SELECT COUNT(*)
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL)           AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY ungraded_courses DESC, s.student_id;


