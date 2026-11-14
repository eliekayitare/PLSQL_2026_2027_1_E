-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4: The AUCA Registrar Module
-- Phase 0: Setup and SQL Baseline
-- Student: Jarwin Monboe (26233)
-- Branch: 26233_jarwin_monboe_assignment4
-- =====================================================================

SET SERVEROUTPUT ON;


-- =====================================================================
-- 0.1 THE LOG TABLE AND SEQUENCE
-- (Drop blocks make this script safe to run more than once.)
-- =====================================================================

BEGIN EXECUTE IMMEDIATE 'DROP TABLE registrar_log'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_action
    CHECK (
        action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1
NOCACHE;


-- =====================================================================
-- 0.2a CAPACITY OVERVIEW
-- Courses with no enrollments still appear (LEFT JOIN, with the
-- Active filter in the ON clause). NULLIF avoids division by zero.
-- =====================================================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100 /
        NULLIF(c.max_students, 0), 1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate DESC NULLS LAST;


-- =====================================================================
-- 0.2b GPA CHECK
-- =====================================================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(4.00, ROUND(AVG(e.score) / 25, 2))
        AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))
) > 0.5
ORDER BY s.student_id;


-- =====================================================================
-- 0.2c WAITING FOR GRADES
-- =====================================================================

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
ORDER BY s.student_id;