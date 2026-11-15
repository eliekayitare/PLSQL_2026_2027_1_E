BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN
            RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2289 THEN
            RAISE;
        END IF;
END;
/

CREATE TABLE REGISTRAR_LOG (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1;

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        100 * COUNT(e.enrollment_id) / NULLIF(c.max_students, 0),
        1
    ) AS fill_pct
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_pct DESC;

WITH student_gpa AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
        s.gpa AS stored_gpa,
        LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS computed_gpa
    FROM students s
    JOIN enrollments e
        ON e.student_id = s.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa
)
SELECT
    student_id,
    student_name,
    stored_gpa,
    computed_gpa
FROM student_gpa
WHERE ABS(NVL(stored_gpa, 0) - computed_gpa) > 0.5
ORDER BY student_id;

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (
        SELECT COUNT(*)
        FROM enrollments e2
        WHERE e2.student_id = s.student_id
        AND e2.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
    AND e.score IS NULL
)
ORDER BY s.student_id;