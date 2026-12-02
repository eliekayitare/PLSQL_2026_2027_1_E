SET SERVEROUTPUT ON;

SELECT
    trigger_name,
    table_name,
    triggering_event,
    trigger_type,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_while_disabled
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT COUNT(*) AS audit_rows_after_enable
FROM enrollment_audit
WHERE enrollment_id = 1;

SELECT
    o.object_name,
    o.object_type,
    o.status,
    t.status AS trigger_status
FROM user_objects o
LEFT JOIN user_triggers t
    ON t.trigger_name = o.object_name
WHERE o.object_name IN (
    'TRG_SUPPORT_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY o.object_type, o.object_name;

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        WHEN e.score IS NOT NULL THEN 'F'
        ELSE NULL
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON s.student_id = e.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '#') <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          WHEN e.score IS NOT NULL THEN 'F'
          ELSE NULL
      END
ORDER BY e.enrollment_id;

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
   AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(email)
ORDER BY student_id;
