
-- ===========================================
-- PHASE 0: SETUP AND BASELINE
-- Student : Umuhoza Chanisse
-- ID      : 27769
-- ===========================================


-- ===========================================
-- 0.1 CREATE REGISTRAR_LOG TABLE
-- ===========================================

CREATE TABLE REGISTRAR_LOG (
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


-- ===========================================
-- 0.2 CREATE REGISTRAR_LOG_SEQ SEQUENCE
-- ===========================================

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;


-- ===========================================
-- 0.3 CAPACITY OVERVIEW
-- ===========================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100,
        1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY
    fill_rate DESC NULLS LAST;


-- ===========================================
-- 0.4 GPA CHECK
-- ===========================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(
        ROUND(AVG(e.score) / 25, 2),
        4.00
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
    NVL(s.gpa, 0) -
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5
ORDER BY s.student_id;


-- ===========================================
-- 0.5 WAITING FOR GRADES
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


