-- Assignment 6 
========================================================
-- Phase 0: Setup and SQL baseline
-- Author : [kayitesi costah] | ID: [20251SEN112]
=========================================================
-- 0.1 Audit table and sequence
CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE TABLE enrollment_audit (
  audit_id      NUMBER        PRIMARY KEY,
  enrollment_id NUMBER,
  student_id    NUMBER,
  course_id     NUMBER,
  action        CHAR(1)       CONSTRAINT ck_audit_action CHECK (action IN ('I','U','D')),
  old_status    VARCHAR2(20),
  new_status    VARCHAR2(20),
  old_score     NUMBER(5,2),
  new_score     NUMBER(5,2),
  old_grade     VARCHAR2(2),
  new_grade     VARCHAR2(2),
  changed_by    VARCHAR2(30)  DEFAULT USER,
  changed_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
);
-- NOTE: adjust the status/score/grade types to match your ENROLLMENTS table.

-- 0.2 Baseline queries (rerun at the end of the project)
-- Q1 Grade mismatches (R5)
SELECT e.enrollment_id, c.course_code, e.score, e.grade AS stored_grade,
       CASE WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            ELSE 'F' END AS correct_grade
FROM   enrollments e
JOIN   courses c ON c.course_id = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '~') <> CASE WHEN e.score >= 90 THEN 'A'
                                 WHEN e.score >= 80 THEN 'B'
                                 WHEN e.score >= 70 THEN 'C'
                                 WHEN e.score >= 60 THEN 'D'
                                 ELSE 'F' END;

-- Q2 Capacity check (R4)
SELECT c.course_id, c.course_code, c.max_students, COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students;

-- Q3 Dirty student data (R1): untrimmed/wrong-case names, non-lowercase or malformed e-mail
SELECT student_id, first_name, last_name, email, status
FROM   students
WHERE  first_name <> INITCAP(TRIM(first_name))
OR     last_name  <> INITCAP(TRIM(last_name))
OR     email      <> LOWER(email)
OR     INSTR(email, '@') < 2
OR     INSTR(email, '.', INSTR(email, '@') + 2) = 0;