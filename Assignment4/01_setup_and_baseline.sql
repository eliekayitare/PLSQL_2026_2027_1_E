----- GPA CHECK -----
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(LEAST(AVG(e.score) / 25, 4), 2) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(
    s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4), 2)
) > 0.5;