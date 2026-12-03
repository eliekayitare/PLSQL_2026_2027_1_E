
-- ============================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- COURSE: INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 0: SETUP AND SQL BASELINE
-- STUDENT NAME: UWANYANA ORNELLA
-- STUDENT ID: 29204
-- ============================================================


-- ============================================================
-- 0.1 CREATE ENROLLMENT_AUDIT TABLE
-- ============================================================

CREATE TABLE ENROLLMENT_AUDIT (
    audit_id       NUMBER PRIMARY KEY,
    enrollment_id  NUMBER,
    student_id     NUMBER,
    course_id      NUMBER,
    action         CHAR(1) CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30) DEFAULT USER,
    changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP
);


-- ============================================================
-- CREATE ENROLLMENT AUDIT SEQUENCE
-- ============================================================

CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;


-- ============================================================
-- VERIFY AUDIT TABLE AND SEQUENCE
-- ============================================================

SELECT table_name
FROM user_tables
WHERE table_name = 'ENROLLMENT_AUDIT';

SELECT sequence_name
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';


-- ============================================================
-- 0.2 BASELINE QUERY 1: GRADE MISMATCHES
-- ============================================================

PROMPT ===== GRADE MISMATCHES =====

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
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
  AND (
      e.grade <> CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END
      OR e.grade IS NULL
  );


-- ============================================================
-- 0.2 BASELINE QUERY 2: COURSE CAPACITY CHECK
-- ============================================================

PROMPT ===== COURSE CAPACITY CHECK =====

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;


-- ============================================================
-- 0.2 BASELINE QUERY 3: STUDENT FORMATTING CHECK
-- ============================================================

PROMPT ===== STUDENT FORMATTING CHECK =====

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name);


-- ============================================================
-- END OF PHASE 0
-- ============================================================
