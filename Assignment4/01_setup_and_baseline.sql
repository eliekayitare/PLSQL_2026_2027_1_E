
-- ===========================================
-- PHASE 0: DATABASE SETUP
-- TASK 0.1: REGISTRAR LOG TABLE
-- ===========================================

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action
    CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE;


-- ===========================================
-- QUERY 2: GPA CHECK
-- ===========================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    LEAST(4.00, ROUND(AVG(e.score) / 25, 2)) AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))) > 0.5
ORDER BY s.student_id;


-- ===========================================
-- QUERY 3: WAITING FOR GRADES
-- ===========================================

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
        AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (SELECT 1 FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL)
ORDER BY s.student_id;















