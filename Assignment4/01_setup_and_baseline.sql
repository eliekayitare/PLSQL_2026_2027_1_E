-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : PHASE 0 - Setup and SQL baseline
-- Author  : Hirwa Joshua | ID: 28324
-- Assumes : tables STUDENTS, COURSES, ENROLLMENTS and sequence ENROLLMENT_SEQ
--           already exist in the schema (created by the course database script)
-- Creates : REGISTRAR_LOG table and REGISTRAR_LOG_SEQ sequence
-- Re-run  : safe, the guard block below drops the old objects first
-- ============================================================================

-- Re-run guard: ignore "does not exist" errors, raise anything else
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log';
EXCEPTION WHEN OTHERS THEN
    IF SQLCODE != -942 THEN RAISE; END IF;   -- ORA-00942: table not found
END;
/
BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION WHEN OTHERS THEN
    IF SQLCODE != -2289 THEN RAISE; END IF;  -- ORA-02289: sequence not found
END;
/

CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE         DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE')
    )
);
CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1 INCREMENT BY 1;

---===(a) Capacity overview===---

SELECT  c.course_code,
        c.course_name,
        c.max_students,
        NVL(COUNT(e.enrollment_id),0)                                  AS active_enrollments,
        c.max_students - NVL(COUNT(e.enrollment_id),0)                 AS seats_left,
        ROUND(100 * NVL(COUNT(e.enrollment_id),0) / c.max_students, 1) AS fill_pct
FROM    courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_pct DESC;

-- (b) GPA check (R7)
SELECT  s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
        s.gpa AS stored_gpa,
        ROUND(SUM((CASE 
        WHEN e.score >= 90 THEN 4.0
        WHEN e.score >= 80 THEN 3.0
        WHEN e.score >= 70 THEN 2.0
        WHEN e.score >= 60 THEN 1.0
        ELSE 0.0 END) * c.credits)
        / NULLIF(SUM(c.credits),0), 2) AS computed_gpa
FROM    students s
JOIN    enrollments e ON e.student_id = s.student_id
JOIN    courses     c ON c.course_id  = e.course_id
WHERE   e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING  ABS(NVL(s.gpa,0) - ROUND(SUM(
    (CASE WHEN e.score >= 90 THEN 4.0
    WHEN e.score >= 80 THEN 3.0
    WHEN e.score >= 70 THEN 2.0
    WHEN e.score >= 60 THEN 1.0
    ELSE 0.0 END) * c.credits)
    / NULLIF(SUM(c.credits),0), 2)) > 0.5
ORDER BY s.student_id;

-- (c) Students waiting for grades (EXISTS)

SELECT  s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
(SELECT COUNT(*) FROM enrollments e2  WHERE e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM    students s
WHERE   EXISTS 
(SELECT 1 FROM enrollments e  WHERE e.student_id = s.student_id AND e.score IS NULL)
ORDER BY s.student_id;


SELECT COUNT(*) FROM enrollments;