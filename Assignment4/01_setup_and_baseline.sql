-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- PURPOSE : Phase 0 - Setup and SQL Baseline for AUCA Registrar Module
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 0.1 The Log Table and Sequence (Rule R8)
-- ----------------------------------------------------------------------------
CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER,
    action      VARCHAR2(30)  NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)  DEFAULT USER,
    logged_at   DATE          DEFAULT SYSDATE,
    CONSTRAINT pk_registrar_log PRIMARY KEY (log_id),
    CONSTRAINT chk_log_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

CREATE SEQUENCE REGISTRAR_LOG_SEQ
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries
-- ----------------------------------------------------------------------------

-- 1. Capacity Overview
-- For every course: course code, course name, max_students, number of Active enrollments,
-- seats left and fill rate in percent (1 decimal place). Courses with no enrollments appear.
-- Order by fill rate, highest first.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left,
       ROUND(COUNT(e.enrollment_id) * 100.0 / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e
  ON c.course_id = e.course_id
 AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC, c.course_code ASC;

-- 2. GPA Check
-- Students whose stored GPA differs by more than 0.5 from the GPA that rule R7 would give them,
-- with both values side by side.
-- Rule R7: GPA = average of student graded scores / 25, rounded to 2 decimal places, max 4.00.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa AS stored_gpa,
       LEAST(ROUND(AVG(e.score) / 25.0, 2), 4.00) AS r7_calculated_gpa,
       ROUND(ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25.0, 2), 4.00)), 2) AS gpa_diff
FROM students s
JOIN enrollments e
  ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25.0, 2), 4.00)) > 0.5
ORDER BY s.student_id ASC;

-- 3. Waiting for Grades
-- Students who have at least one enrollment without a score, with the number of ungraded courses.
-- Using a subquery and EXISTS (not a join).
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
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
ORDER BY s.student_id ASC;
