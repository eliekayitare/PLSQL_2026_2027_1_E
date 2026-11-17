
-- =========================================================================
-- AUCA Registrar Module - Phase 0 & Setup Script (01_setup_and_baseline.sql)
-- Student ID: 29677
-- =========================================================================
--SQL1:Creating a table.
CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_action
    CHECK (
        action IN ( 'ENROLL','ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED','GPA_UPDATE')
    )
);

--SQL 2: Capacity overview.
SELECT c.course_code, c.course_name, c.max_students,
COUNT( CASE
WHEN e.status = 'Active' THEN 1
END ) AS active_enrollments, c.max_students -
COUNT(
CASE
WHEN e.status='Active' THEN 1
END
) AS seats_left,
ROUND(
(
COUNT(
CASE
WHEN e.status='Active' THEN 1
END
) / c.max_students
) * 100, 1
) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
ON c.course_id = e.course_id
GROUP BY
c.course_code, c.course_name, c.max_students
ORDER BY fill_rate DESC;

--SQL 3: GPA check.
SELECT s.student_id, s.first_name, s.last_name, s.gpa AS stored_gpa,
  LEAST(
        ROUND(AVG(e.score)/25,2), 4)
        AS calculated_gpa
FROM students s
JOIN enrollments e
ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(
    s.gpa -
    LEAST(
        ROUND(AVG(e.score)/25,2),4) ) > 0.5;

--SQL 4: Waiting for grades.
SELECT s.student_id, s.first_name, s.last_name,(
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
        AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS
(
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
    AND e.score IS NULL
);
