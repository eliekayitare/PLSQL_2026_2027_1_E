SET SERVEROUTPUT ON;

-- =========================================================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Isano Manyovu Prince Julien  ID: 29762
-- =========================================================================

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE REGISTRAR_LOG CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE REGISTRAR_LOG_SEQ';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Create Sequence and Table for Logging (Rule R8)[cite: 1, 3]
CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1 INCREMENT BY 1;

CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),[cite: 2, 3]
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,[cite: 3]
    logged_at   DATE DEFAULT SYSDATE[cite: 3]
);
/


-- =========================================================================
-- 0.2 SQL Baseline Queries
-- =========================================================================

-- 1. Capacity Overview: Course stats, seats left, and fill rate % (ordered highest first)[cite: 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e_active.active_count, 0) AS active_enrollments,
    (c.max_students - NVL(e_active.active_count, 0)) AS seats_left,
    ROUND((NVL(e_active.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM COURSES c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM ENROLLMENTS
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;


-- 2. GPA Check: Students whose stored GPA differs by more than 0.5 from R7 calculated GPA
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    ROUND(NVL(g.avg_score, 0) / 25, 2) AS calculated_gpa,
    ABS(s.gpa - ROUND(NVL(g.avg_score, 0) / 25, 2)) AS gpa_difference
FROM STUDENTS s
JOIN (
    SELECT student_id, AVG(score) AS avg_score
    FROM ENROLLMENTS
    WHERE score IS NOT NULL
    GROUP BY student_id
) g ON s.student_id = g.student_id
WHERE ABS(s.gpa - ROUND(g.avg_score / 25, 2)) > 0.5;


-- 3. Waiting for Grades: Students with at least one ungraded enrollment (using subquery / EXISTS, no join)[cite: 4]
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    (
        SELECT COUNT(*) 
        FROM ENROLLMENTS e 
        WHERE e.student_id = s.student_id AND e.score IS NULL
    ) AS ungraded_count
FROM STUDENTS s
WHERE EXISTS (
    SELECT 1 
    FROM ENROLLMENTS e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);