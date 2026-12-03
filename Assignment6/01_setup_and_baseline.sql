
-- 0.1 Sequence and ENROLLMENT_AUDIT table
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE enrollment_audit_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE';
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1) NOT NULL CHECK (action IN (''I'', ''U'', ''D'')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30) DEFAULT USER,
                changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP
            )';
    END IF;
END;
/

-- 0.2 Baseline Query 1: Grade mismatches (rule R5: >=90 A, >=80 B, >=70 C, >=60 D, <60 F)
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score IS NULL THEN NULL
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS expected_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id  = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <> CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;

-- 0.2 Baseline Query 2: Capacity check (Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
      AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 0.2 Baseline Query 3: Formatting check on STUDENTS
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;