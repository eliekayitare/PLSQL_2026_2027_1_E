-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Phase 0: Setup and SQL Baseline
-- Author : Hornella Murerwa | ID: 28229
-- Branch : 28229_hornella_murerwa_assignment4
-- Database: XEPDB1, lecturer user
-- Run with: Run Script (F5) in SQL Developer
-- ============================================================


-- ============ 0.1 The log table ============

-- Drop the table and sequence first (only if they exist) so this
-- script can be re-run safely. ORA-00942 = table does not exist,
-- ORA-02289 = sequence does not exist; anything else is re-raised.
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN RAISE; END IF;
END;
/

-- REGISTRAR_LOG records every enrollment, rejected enrollment, score
-- change and GPA change (rule R8). logged_by and logged_at default to
-- the current database user and time, so callers never have to supply
-- them. The CHECK constraint limits action to the five allowed values.
CREATE TABLE registrar_log (
  log_id      NUMBER          PRIMARY KEY,
  action      VARCHAR2(30)    NOT NULL,
  student_id  NUMBER,
  course_id   NUMBER,
  details     VARCHAR2(400),
  logged_by   VARCHAR2(30)    DEFAULT USER,
  logged_at   DATE            DEFAULT SYSDATE,
  CONSTRAINT ck_registrar_log_action
    CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE',
                      'SCORE_REJECTED', 'GPA_UPDATE'))
);

-- Sequence that supplies log_id values, starting at 1.
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;


-- ============ 0.2 SQL baseline (snapshot of the current data) ============

-- Sanity check: the Phase 4 test expects 75 enrollments.
SELECT COUNT(*) AS enrollment_rows FROM enrollments;


-- Baseline 1: Capacity overview.
-- LEFT JOIN from courses keeps courses with no enrollments. The
-- 'Active' filter sits in the ON clause (not WHERE) so that a course
-- whose enrollments are all inactive still appears with a count of 0.
-- COUNT(e.enrollment_id) counts only matched rows, so unmatched
-- courses give 0. Fill rate = active / max_students * 100, 1 decimal.
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                              AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id)             AS seats_left,
       ROUND(COUNT(e.enrollment_id) / c.max_students * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;


-- Baseline 2: GPA check.
-- The inline view computes the GPA that rule R7 would give each
-- student: average of graded scores / 25, rounded to 2 decimals and
-- capped at 4.00 with LEAST. Students with no graded score do not
-- appear in the inline view, so they are excluded (R7 only applies to
-- students with at least one graded course). The outer WHERE keeps
-- students whose stored GPA is more than 0.5 away from that value.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa                              AS stored_gpa,
       r7.calc_gpa                        AS r7_gpa
FROM students s
JOIN (
  SELECT student_id,
         LEAST(ROUND(AVG(score) / 25, 2), 4) AS calc_gpa
  FROM enrollments
  WHERE score IS NOT NULL
  GROUP BY student_id
) r7 ON r7.student_id = s.student_id
WHERE ABS(s.gpa - r7.calc_gpa) > 0.5
ORDER BY ABS(s.gpa - r7.calc_gpa) DESC;


-- Baseline 3: Waiting for grades.
-- EXISTS (not a join) finds students with at least one enrollment
-- that has no score yet. A scalar subquery in the SELECT list counts
-- how many such enrollments each of those students has.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       (SELECT COUNT(*)
        FROM enrollments e2
        WHERE e2.student_id = s.student_id
          AND e2.score IS NULL)            AS ungraded_courses
FROM students s
WHERE EXISTS (
  SELECT 1
  FROM enrollments e
  WHERE e.student_id = s.student_id
    AND e.score IS NULL
)
ORDER BY ungraded_courses DESC, s.student_id;
