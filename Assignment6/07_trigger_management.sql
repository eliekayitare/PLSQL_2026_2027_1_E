SET SERVEROUTPUT ON;

SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name LIKE 'TRG\_%' ESCAPE '\'
 ORDER BY table_name, trigger_name;

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

SELECT COUNT(*) AS audit_rows_for_enrollment_1 FROM enrollment_audit WHERE enrollment_id = 1;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';

SELECT t.trigger_name, t.status AS enabled_status, o.status AS valid_status
  FROM user_triggers t
  JOIN user_objects o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
 WHERE t.trigger_name LIKE 'TRG\_%' ESCAPE '\'
 ORDER BY t.trigger_name;

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name IN ('TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG')
 ORDER BY object_name, object_type;

SELECT enrollment_id, student_name, course_code, score, stored_grade, correct_grade
  FROM (SELECT e.enrollment_id,
               s.first_name || ' ' || s.last_name AS student_name,
               c.course_code,
               e.score,
               e.grade AS stored_grade,
               CASE
                   WHEN e.score >= 90 THEN 'A'
                   WHEN e.score >= 80 THEN 'B'
                   WHEN e.score >= 70 THEN 'C'
                   WHEN e.score >= 60 THEN 'D'
                   ELSE 'F'
               END AS correct_grade
          FROM enrollments e
          JOIN students s ON s.student_id = e.student_id
          JOIN courses c  ON c.course_id  = e.course_id
         WHERE e.score IS NOT NULL)
 WHERE stored_grade IS NULL
    OR stored_grade <> correct_grade
 ORDER BY enrollment_id;

SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
  FROM courses c
  JOIN enrollments e ON e.course_id = c.course_id
 WHERE e.status = 'Active'
 GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
 ORDER BY c.course_id;

SELECT student_id, first_name, last_name, email
  FROM students
 WHERE email      <> LOWER(email)
    OR first_name <> INITCAP(first_name)
    OR last_name  <> INITCAP(last_name)
 ORDER BY student_id;
