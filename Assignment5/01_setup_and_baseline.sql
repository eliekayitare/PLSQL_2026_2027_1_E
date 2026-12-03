
SET SERVEROUTPUT ON;
SET LINESIZE 150;
SET PAGESIZE 100;

PROMPT ==========================================
PROMPT ASSIGNMENT 5 - PHASE 0 BASELINE
PROMPT ==========================================

PROMPT
PROMPT 1. TUITION BASELINE

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
   AND e.status = 'Active'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;

PROMPT
PROMPT 2. COMPUTER SCIENCE GRADE DISTRIBUTION

SELECT
    c.course_code,
    COUNT(CASE WHEN e.grade = 'A' THEN 1 END) AS grade_a,
    COUNT(CASE WHEN e.grade = 'B' THEN 1 END) AS grade_b,
    COUNT(CASE WHEN e.grade = 'C' THEN 1 END) AS grade_c,
    COUNT(CASE WHEN e.grade = 'D' THEN 1 END) AS grade_d,
    COUNT(CASE WHEN e.grade = 'F' THEN 1 END) AS grade_f,
    COUNT(CASE WHEN e.grade IS NULL THEN 1 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
WHERE c.course_code LIKE 'CS%'
GROUP BY c.course_code
ORDER BY c.course_code;

PROMPT
PROMPT 3. EXISTING STANDALONE FUNCTIONS AND PROCEDURES

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

PROMPT
PROMPT ==========================================
PROMPT PHASE 0 BASELINE COMPLETED
PROMPT ==========================================
