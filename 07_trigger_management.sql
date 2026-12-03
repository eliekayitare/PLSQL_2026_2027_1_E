
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 5.2: TRIGGER MANAGEMENT AND FINAL VALIDATION
-- Student: Ishimwe Vanessa
-- Student ID: 27968
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- 1. REPAIR EXISTING GRADES
-- =====================================================

PROMPT =========================================
PROMPT 1. REPAIR EXISTING GRADES
PROMPT =========================================

BEGIN
    UPDATE enrollments
    SET score = score
    WHERE score IS NOT NULL;

    DBMS_OUTPUT.PUT_LINE(
        'Grades recalculated: ' || SQL%ROWCOUNT
    );

    COMMIT;
END;
/

-- =====================================================
-- 2. LIST ALL TRIGGERS
-- =====================================================

PROMPT =========================================
PROMPT 2. CURRENT TRIGGER STATUS
PROMPT =========================================

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
ORDER BY table_name, trigger_name;


-- =====================================================
-- 3. DISABLE AUDIT TRIGGER
-- =====================================================

PROMPT =========================================
PROMPT 3. DISABLE AUDIT TRIGGER
PROMPT =========================================

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- =====================================================
-- 4. TEST AUDIT TRIGGER DISABLED
-- =====================================================

PROMPT =========================================
PROMPT 4. AUDIT DISABLE TEST
PROMPT =========================================

PROMPT Audit rows before update:

SELECT COUNT(*) AS audit_rows_before
FROM enrollment_audit
WHERE enrollment_id = 1;

SAVEPOINT before_audit_test;

UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;

PROMPT Audit rows after update:

SELECT COUNT(*) AS audit_rows_after
FROM enrollment_audit
WHERE enrollment_id = 1;

ROLLBACK TO before_audit_test;

PROMPT Test update rolled back.


-- =====================================================
-- 5. ENABLE AUDIT TRIGGER
-- =====================================================

PROMPT =========================================
PROMPT 5. ENABLE AUDIT TRIGGER
PROMPT =========================================

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- =====================================================
-- 6. VERIFY ALL ASSIGNMENT TRIGGERS
-- =====================================================

PROMPT =========================================
PROMPT 6. VERIFY ALL TRIGGERS
PROMPT =========================================

SELECT trigger_name,
       table_name,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_STUDENTS_STATUS_CASCADE'
)
ORDER BY trigger_name;


-- =====================================================
-- 7. VERIFY OBJECT VALIDITY
-- =====================================================

PROMPT =========================================
PROMPT 7. OBJECT VALIDATION
PROMPT =========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG',
    'REPORT_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_STUDENTS_STATUS_CASCADE'
)
ORDER BY object_type, object_name;

PROMPT Compilation errors:

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE name IN (
    'TRG_SUPPORT_PKG',
    'REPORT_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_STUDENTS_STATUS_CASCADE'
)
ORDER BY name, sequence;


-- =====================================================
-- 8. BASELINE CHECK 1: GRADE MISMATCHES
-- =====================================================

PROMPT =========================================
PROMPT 8. GRADE MISMATCH CHECK
PROMPT =========================================

SELECT e.enrollment_id,
       s.first_name || ' ' || s.last_name AS student_name,
       c.course_code,
       e.score,
       e.grade AS stored_grade,
       CASE
           WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
           WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
           WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
           WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
           ELSE 'F'
       END AS correct_grade
FROM enrollments e
JOIN students s
    ON s.student_id = e.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND e.grade IS NOT NULL
  AND e.grade <>
      CASE
          WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
          WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
          WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
          WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
          ELSE 'F'
      END
ORDER BY e.enrollment_id;


-- =====================================================
-- 9. BASELINE CHECK 2: COURSE CAPACITY
-- =====================================================

PROMPT =========================================
PROMPT 9. COURSE CAPACITY CHECK
PROMPT =========================================

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id,
         c.course_code,
         c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


-- =====================================================
-- 10. BASELINE CHECK 3: STUDENT FORMATTING
-- =====================================================

PROMPT =========================================
PROMPT 10. STUDENT FORMATTING CHECK
PROMPT =========================================

SELECT student_id,
       first_name,
       last_name,
       email
FROM students
WHERE first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
   OR email <> LOWER(TRIM(email))
ORDER BY student_id;


-- =====================================================
-- 11. FINAL TRIGGER STATUS
-- =====================================================

PROMPT =========================================
PROMPT 11. FINAL TRIGGER STATUS
PROMPT =========================================

SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'TRG_STUDENTS_STATUS_CASCADE'
)
ORDER BY trigger_name;

PROMPT =========================================
PROMPT PHASE 5.2 COMPLETED
PROMPT =========================================
