-- ============================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 0: SETUP AND SQL BASELINE
-- Student ID: 28036
-- Name: Ghislaine Isimbi Kabera
-- QUESTION 0.1: CREATE REGISTRAR LOG TABLE
-- Purpose: Store enrollment, score and GPA actions
-- Business Rule: R8
-- ============================================

CREATE TABLE REGISTRAR_LOG (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_action
    CHECK (action IN (
        'ENROLL',
        'ENROLL_REJECTED',
        'SCORE',
        'SCORE_REJECTED',
        'GPA_UPDATE'
    ))
);

-- Create sequence for unique log IDs
CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1;


-- QUESTION 0.2(a): CAPACITY OVERVIEW

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100 /
        NULLIF(c.max_students, 0), 1
    ) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate_percent DESC;


-- ============================================
-- QUESTION 0.2(b): GPA CHECK
-- Purpose: Find students whose stored GPA differs
-- by more than 0.5 from the calculated GPA
-- Business Rule: R7
-- ============================================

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
) > 0.5;


-- ============================================
-- QUESTION 0.2(c): WAITING FOR GRADES
-- Purpose: Find students with ungraded courses
-- Uses a correlated subquery instead of a JOIN
-- ============================================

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


