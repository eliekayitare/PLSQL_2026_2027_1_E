-- =====================================================
-- AUCA REGISTRAR MODULE
-- Assignment 4 - Phase 0
-- Author: Timee Niwe
-- Student ID: 20251SEN047
-- =====================================================

-- 1. CREATE REGISTRAR_LOG TABLE

CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_action
    CHECK (action IN (
        'ENROLL',
        'ENROLL_REJECTED',
        'SCORE',
        'SCORE_REJECTED',
        'GPA_UPDATE'
    ))
);
-- =====================================================
-- 2. CREATE REGISTRAR_LOG_SEQ
-- =====================================================

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;
-- =====================================================
-- 3. CAPACITY OVERVIEW
-- =====================================================
SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND(
        COUNT(CASE WHEN e.status = 'Active' THEN 1 END) * 100 /
        NULLIF(c.max_students, 0),
        1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate DESC NULLS LAST;

-- =====================================================
-- 4. GPA check
-- =====================================================
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(LEAST(AVG(e.score) / 25, 4.00), 2) AS calculated_gpa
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
    s.gpa - LEAST(AVG(e.score) / 25, 4.00)
) > 0.5
ORDER BY s.student_id;
-- =====================================================
-- 5. Waiting for Grades
-- =====================================================
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    COUNT(*) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
      AND e.score IS NULL
)
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;