--PHASE 0: Setup and SQL Baseline
--ID: 29752  Names:IRADUKUNDA Pacifique
--==================================================

--0.1 checking for REGISTRAR_LOG and REGISTRAR_LOG_SEQ 
SELECT column_name,
       data_type,
       data_length,
       nullable,
       data_default
FROM user_tab_columns
WHERE table_name = 'REGISTRAR_LOG'
ORDER BY column_id;

SELECT constraint_name,
       constraint_type,
       status 
FROM user_constraints
WHERE table_name = 'REGISTRAR_LOG';

--=======================================================
--0.2 SQL baseline
--TUITION BASELINE

SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name,
COUNT(e.enrollment_id) AS active_enrollments, NVL(SUM(c.credits), 0) AS total_credits,
NVL(SUM(c.credits), 0) * 150000 AS tuition FROM students s LEFT JOIN enrollments e
    ON s.student_id = e.student_id AND e.status = 'Active'
    LEFT JOIN courses c ON e.course_id = c.course_id
    WHERE s.student_id BETWEEN 1001 AND 1010 GROUP BY
    s.student_id, s.first_name, s.last_name ORDER BY s.student_id;

--GRADE DISTRIBUTION
SELECT c.course_id, c.course_code, c.course_name,
    SUM(CASE WHEN e.score >= 90 THEN 1
        ELSE 0
    END) AS grade_A,
    SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1
        ELSE 0
    END) AS grade_B,
    SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1
        ELSE 0
    END) AS grade_C,
    SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1
        ELSE 0
    END) AS grade_D,
    SUM(CASE WHEN e.score < 60 THEN 1
        ELSE 0
    END) AS grade_F,
    SUM(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL THEN 1
        ELSE 0
    END) AS ungraded_enrollments

FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE UPPER(TRIM(c.department)) = 'COMPUTER SCIENCE' GROUP BY
    c.course_id, c.course_code, c.course_name ORDER BY c.course_code;

--Current objects   
SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
--=============================================================================

