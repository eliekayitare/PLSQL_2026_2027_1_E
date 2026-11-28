-- ============================================================================
-- Phase 0: Audit Table, Sequence, and Pre-Trigger SQL Baseline Queries
-- Author : Iranzi Fidele | ID: 29604
-- ============================================================================

-- 0.1 Create ENROLLMENT_AUDIT table and sequence
CREATE TABLE enrollment_audit (
    audit_id       NUMBER        CONSTRAINT pk_enrollment_audit PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1)       CONSTRAINT chk_enrollment_audit_action
                                 CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30)  DEFAULT USER NOT NULL,
    changed_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;
    
    -- Query 1: Grade mismatches against Rule R5
-- (Score rounded to nearest 0.5; 90+ -> A, 80+ -> B, 70+ -> C, 60+ -> D, <60 -> F)
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, '~~') <> NVL(
        CASE
            WHEN e.score IS NULL THEN NULL
            WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
            WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
            WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
            WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
            ELSE 'F'
        END,
        '~~'
      )
ORDER BY e.enrollment_id;

-- Query 2: Capacity check (courses where Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

-- Query 3: Formatting check on STUDENTS (email not LOWER, or first/last name not INITCAP)
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
ORDER BY student_id;
    