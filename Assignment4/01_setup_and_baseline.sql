
-- PHASE 0: setup and baseline SQLN

SET SERVEROUTPUT ON;

-- 0.1 REGISTRAR_LOG and sequence
CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE,
    CONSTRAINT registrar_log_action_ck
      CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                        'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- 0.2 Capacity overview: courses with no enrollments must still appear.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
       c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
       ROUND(
         100 * COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
             / NULLIF(c.max_students, 0), 1
       ) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_percent DESC NULLS LAST;

-- GPA check
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.gpa AS stored_gpa,
       ROUND(AVG(e.score) / 25, 2) AS calculated_gpa
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) > 0.5
ORDER BY s.student_id;
-- waiting for grade
SELECT s.student_id, s.first_name, s.last_name,
       (SELECT COUNT(*)
          FROM enrollments e
         WHERE e.student_id = s.student_id
           AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
      AND e.score IS NULL
)
ORDER BY s.student_id;
