Section A: Recap of Previous Chapters 




A1: 
-- ===========================================
-- TASK A1: Student Performance Ranking
-- Student 1: Umuhoza Chanisse | ID: 27769
-- Student 2: CYOMORO Bruce | ID: 29843
-- ===========================================

WITH student_performance AS (
    SELECT
        s.student_id,
        s.first_name || ' ' || s.last_name AS full_name,
        COUNT(e.score) AS graded_courses,
        ROUND(AVG(e.score), 1) AS average_score,
        MAX(e.score) AS highest_score
    FROM students s
    JOIN enrollments e
        ON s.student_id = e.student_id
    WHERE e.score IS NOT NULL
    GROUP BY
        s.student_id,
        s.first_name,
        s.last_name
)
SELECT
    full_name,
    graded_courses,
    average_score,
    highest_score,
    RANK() OVER (ORDER BY average_score DESC) AS student_rank
FROM student_performance
WHERE average_score >= 85
ORDER BY student_rank;

