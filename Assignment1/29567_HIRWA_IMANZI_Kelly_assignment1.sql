-- Using the NOT IN operator paired with a subquery to identify courses that have never had a single corresponding entry in the enrollments table.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments
    WHERE course_id IS NOT NULL );











