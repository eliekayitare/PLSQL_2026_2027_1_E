-- ============================================================================
-- Assignment 4 - Phase 0: Setup and SQL Baseline
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

-- 0.1 Sequence and REGISTRAR_LOG table
DROP TABLE registrar_log CASCADE CONSTRAINTS;
DROP SEQUENCE registrar_log_seq;

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

CREATE TABLE registrar_log (
    log_id      NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
    action      VARCHAR2(30)  CONSTRAINT nn_registrar_log_action NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)  DEFAULT USER    CONSTRAINT nn_registrar_log_user NOT NULL,
    logged_at   DATE          DEFAULT SYSDATE CONSTRAINT nn_registrar_log_date NOT NULL,
    CONSTRAINT chk_registrar_log_action
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

-- 0.2 Baseline Query 1: Capacity overview (highest fill rate first, include 0 enrollments)
SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    (c.max_students - COUNT(e.enrollment_id)) AS seats_left,
    ROUND(
        CASE
            WHEN c.max_students > 0 THEN (COUNT(e.enrollment_id) * 100.0) / c.max_students
            ELSE 0
        END,
        1
    ) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY
    fill_rate_pct DESC,
    c.course_code;

-- 0.2 Baseline Query 2: GPA check (stored GPA vs R7 GPA differing by > 0.5)
WITH calc_gpa AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
        s.gpa AS stored_gpa,
        ROUND(LEAST(AVG(e.score) / 25, 4.00), 2) AS r7_gpa
    FROM students s
    JOIN enrollments e
      ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa
)
SELECT
    student_id,
    student_name,
    stored_gpa,
    r7_gpa,
    ROUND(ABS(NVL(stored_gpa, 0) - r7_gpa), 2) AS diff_val
FROM calc_gpa
WHERE ABS(NVL(stored_gpa, 0) - r7_gpa) > 0.5
ORDER BY
    student_id;

-- 0.2 Baseline Query 3: Waiting for grades (subquery / EXISTS, no join)
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    (
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
          AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
      AND e.score IS NULL
)
ORDER BY
    s.student_id;