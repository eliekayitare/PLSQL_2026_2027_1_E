-- ===========================================
-- ASSIGNMENT 4
-- PHASE 0: SETUP AND SQL BASELINE
-- Names: Nelia Pius Okumu
-- ID:  28215
-- ===========================================

-- ===========================================
-- 0.1 REGISTRAR LOG TABLE
-- ===========================================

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

CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;

DESC registrar_log;

SELECT sequence_name, last_number
FROM user_sequences
WHERE sequence_name = 'REGISTRAR_LOG_SEQ';


-- ===========================================
-- 0.2 (a) SQL BASELINE
-- Capacity overview
-- ===========================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND(
        COUNT(CASE WHEN e.status = 'Active' THEN 1 END)
        / NULLIF(c.max_students, 0) * 100,
        1
    ) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate_percent DESC;

-- ===========================================
-- 0.2 (b) GPA CHECK
-- Find students whose stored GPA differs
-- by more than 0.5 from the calculated GPA.
-- ===========================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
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
    s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5;

-- ===========================================
-- 0.2 (c) WAITING FOR GRADES
-- Find students with at least one enrollment
-- without a score and count ungraded courses.
-- Uses EXISTS and a subquery, not a JOIN.
-- ===========================================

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

