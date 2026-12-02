SET SERVEROUTPUT ON

-- 0.2a Grade mismatches
SELECT e.enrollment_id, s.first_name||' '||s.last_name AS student_name, c.course_code, 
       e.score, e.grade AS stored_grade,
       CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END AS correct_grade
FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses c ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND e.grade <> CASE
         WHEN e.score >= 90 THEN 'A'
         WHEN e.score >= 80 THEN 'B'
         WHEN e.score >= 70 THEN 'C'
         WHEN e.score >= 60 THEN 'D'
         ELSE 'F'
       END;

-- 0.2b Capacity check
SELECT c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- 0.2c Formatting check
SELECT student_id, first_name, last_name, email
FROM students
WHERE email <> LOWER(email) 
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);