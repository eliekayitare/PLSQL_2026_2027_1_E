
-- ===========================================
-- AUCA REGISTRAR MODULE
-- PHASE 0: SETUP AND SQL BASELINE
-- Author: Mazimpaka Ikirezi Ora Lesly
-- Student ID: 27802
-- ===========================================


-- ===========================================
-- 0.1 CREATE REGISTRAR_LOG TABLE
-- ===========================================

BEGIN
    EXECUTE IMMEDIATE '
        CREATE TABLE registrar_log (
            log_id NUMBER PRIMARY KEY,
            action VARCHAR2(30) NOT NULL,
            student_id NUMBER,
            course_id NUMBER,
            details VARCHAR2(400),
            logged_by VARCHAR2(30) DEFAULT USER,
            logged_at DATE DEFAULT SYSDATE,
            CONSTRAINT chk_registrar_action
            CHECK (action IN (
                ''ENROLL'',
                ''ENROLL_REJECTED'',
                ''SCORE'',
                ''SCORE_REJECTED'',
                ''GPA_UPDATE''
            ))
        )';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN
            RAISE;
        END IF;
END;
/

-- ===========================================
-- 0.1 CREATE REGISTRAR_LOG_SEQ
-- ===========================================

BEGIN
    EXECUTE IMMEDIATE
        'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -955 THEN
            RAISE;
        END IF;
END;
/

-- ===========================================
-- 0.2 CAPACITY OVERVIEW
-- ===========================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(
        CASE WHEN e.status = 'Active' THEN 1 END
    ) AS active_enrollments,
    c.max_students -
    COUNT(
        CASE WHEN e.status = 'Active' THEN 1 END
    ) AS seats_left,
    ROUND(
        COUNT(
            CASE WHEN e.status = 'Active' THEN 1 END
        ) / NULLIF(c.max_students, 0) * 100,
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


-- ===========================================
-- 0.2 GPA CHECK
-- ===========================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(
        ROUND(AVG(e.score) / 25, 2),
        4.00
    ) AS calculated_gpa,
    ABS(
        s.gpa -
        LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
    ) AS difference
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
    s.gpa -
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5
ORDER BY difference DESC;


-- ===========================================
-- 0.2 STUDENTS WAITING FOR GRADES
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


-- ===========================================
-- VERIFY TABLE AND SEQUENCE
-- ===========================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'REGISTRAR_LOG',
    'REGISTRAR_LOG_SEQ'
)
ORDER BY object_type, object_name;


-- ===========================================
-- END OF PHASE 0
-- ===========================================
