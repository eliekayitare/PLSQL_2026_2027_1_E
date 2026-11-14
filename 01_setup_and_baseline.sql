-- ============================================================================
-- 1. FRAMEWORK SETUP: LOGGING TABLE AND SEQUENCE
-- ============================================================================

CREATE SEQUENCE REGISTRAR_LOG_SEQ 
    START WITH 1 
    INCREMENT BY 1 
    NOCACHE;

CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER DEFAULT REGISTRAR_LOG_SEQ.NEXTVAL CONSTRAINT pk_registrar_log PRIMARY KEY,
    timestamp   TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    action      VARCHAR2(20) NOT NULL,
    student_id  NUMBER NULL,
    course_id   VARCHAR2(10) NULL,
    message     VARCHAR2(4000) NOT NULL,
    CONSTRAINT chk_log_action CHECK (action IN ('ENROLL_SUCCESS', 'ENROLL_REJECT', 'SCORE_UPDATE', 'GPA_UPDATE', 'BATCH_SUMMARY'))
);

-- ============================================================================
-- 2. BASELINE QUERIES (For your Documentation/README snapshot)
-- ============================================================================

-- Query A: Course capacity and current fill rates
SELECT 
    c.course_id, 
    c.course_name, 
    c.max_students,
    COUNT(e.student_id) AS current_enrollments,
    (c.max_students - COUNT(e.student_id)) AS seats_remaining
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Enrolled'
GROUP BY c.course_id, c.course_name, c.max_students
ORDER BY c.course_id;

-- Query B: Identifying inconsistent or mismatched student GPAs vs current scores
WITH RuleR5_and_R7_GPA AS (
    SELECT 
        student_id,
        -- Rule R7: Average of scores / 25, capped at 4.00, rounded to 2 decimal places
        ROUND(
            LEAST(
                AVG(
                    -- Rule R5: Simulating rounding individual scores to nearest 0.5 first
                    ROUND(score * 2) / 2
                ) / 25, 
                4.00
            ), 
            2
        ) AS r7_calculated_gpa
    FROM enrollments
    WHERE score IS NOT NULL -- Rule R7 requirement: Only calculated if they have a graded course
    GROUP BY student_id
)
SELECT 
    s.student_id,
    s.gpa AS stored_gpa,
    r7.r7_calculated_gpa AS rule_r7_gpa,
    ROUND(ABS(s.gpa - r7.r7_calculated_gpa), 2) AS gpa_difference
FROM students s
JOIN RuleR5_and_R7_GPA r7 ON s.student_id = r7.student_id
WHERE ABS(s.gpa - r7.r7_calculated_gpa) > 0.5
ORDER BY gpa_difference DESC;



-- Query C: Locating active courses with missing/ungraded records by using EXISTS
SELECT 
    c.course_id, 
    c.course_name,
    (
        SELECT COUNT(*) 
        FROM enrollments e 
        WHERE e.course_id = c.course_id 
          AND e.score IS NULL 
          AND e.status = 'Enrolled'
    ) AS ungraded_count
FROM courses c
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.course_id = c.course_id 
      AND e.score IS NULL 
      AND e.status = 'Enrolled'
)
ORDER BY ungraded_count DESC;

