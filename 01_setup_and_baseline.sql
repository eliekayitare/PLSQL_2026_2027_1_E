--Task to do  : 01_setup_and_baseline.sql
-- what Query Will Do : 0 - Setup and SQL Baseline
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt > 0 THEN
        EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit CASCADE CONSTRAINTS';
    END IF;
 SELECT COUNT(*)
    INTO v_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt > 0 THEN
        EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
    END IF;
END;
/

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

CREATE TABLE enrollment_audit (
    audit_id      NUMBER PRIMARY KEY,
    enrollment_id NUMBER NOT NULL,
    student_id    NUMBER NOT NULL,
    course_id     NUMBER NOT NULL,
    action        CHAR(1) NOT NULL
                  CONSTRAINT chk_audit_action CHECK (action IN ('I', 'U', 'D')),
    old_status    VARCHAR2(20),
    new_status    VARCHAR2(20),
    old_score     NUMBER(5,2),
    new_score     NUMBER(5,2),
    old_grade     VARCHAR2(2),
    new_grade     VARCHAR2(2),
    changed_by    VARCHAR2(30) DEFAULT USER NOT NULL,
    changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);
-- Baseline Query 1: Grade mismatches on graded enrollments
SELECT
    e.enrollment_id,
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
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <> CASE
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;
-- Baseline Query 2: Courses exceeding max_students for Active enrollments
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
 AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;
-- Baseline Query 3: Student name and email formatting check
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email IS NULL
   OR email <> LOWER(email)
   OR first_name IS NULL
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name IS NULL
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;