
-- =====================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - Database Development with PL/SQL
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 0: SETUP AND SQL BASELINE
-- Author: Isaro Roxane
-- Student ID: 28762
-- =====================================================


-- =====================================================
-- TASK 0.1: CREATE REGISTRAR_LOG TABLE
-- =====================================================

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_log_action
    CHECK (action IN (
        'ENROLL',
        'ENROLL_REJECTED',
        'SCORE',
        'SCORE_REJECTED',
        'GPA_UPDATE'
    ))
);


-- =====================================================
-- TASK 0.1: CREATE REGISTRAR_LOG_SEQ SEQUENCE
-- =====================================================

CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;


-- =====================================================
-- TASK 0.2.1: CAPACITY OVERVIEW
-- Shows course capacity, active enrollments,
-- seats left and fill rate.
-- =====================================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100 /
        NULLIF(c.max_students, 0),
        1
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


-- =====================================================
-- TASK 0.2.2: GPA CHECK
-- Finds students whose stored GPA differs by
-- more than 0.5 from their calculated GPA.
-- =====================================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(
        LEAST(AVG(e.score) / 25, 4),
        2
    ) AS calculated_gpa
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
    s.gpa - ROUND(
        LEAST(AVG(e.score) / 25, 4),
        2
    )
) > 0.5;


-- =====================================================
-- TASK 0.2.3: WAITING FOR GRADES
-- Finds students with at least one enrollment
-- that does not have a score.
-- Uses a subquery and EXISTS, not a JOIN.
-- =====================================================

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


-- =====================================================
-- END OF PHASE 0
-- =====================================================
