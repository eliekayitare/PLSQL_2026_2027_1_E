
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 0: SETUP AND BASELINE
-- Student: Ishimwe Vanessa
-- Student ID: 27968
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- 1. CREATE AUDIT TABLE IF IT DOES NOT EXIST
-- =====================================================

PROMPT =========================================
PROMPT PHASE 0.1 - AUDIT TABLE SETUP
PROMPT =========================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id       NUMBER PRIMARY KEY,
                enrollment_id  NUMBER,
                student_id     NUMBER,
                course_id      NUMBER,
                action         CHAR(1) NOT NULL,
                old_status     VARCHAR2(20 BYTE),
                new_status     VARCHAR2(20 BYTE),
                old_score      NUMBER(5,2),
                new_score      NUMBER(5,2),
                old_grade      VARCHAR2(2 BYTE),
                new_grade      VARCHAR2(2 BYTE),
                changed_by     VARCHAR2(30) DEFAULT USER,
                changed_at     TIMESTAMP DEFAULT SYSTIMESTAMP,
                CONSTRAINT chk_enrollment_audit_action
                    CHECK (action IN (''I'', ''U'', ''D''))
            )';

        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT table already exists. Reusing it.');
    END IF;
END;
/

-- =====================================================
-- 2. CREATE AUDIT SEQUENCE IF IT DOES NOT EXIST
-- =====================================================

PROMPT =========================================
PROMPT PHASE 0.2 - AUDIT SEQUENCE SETUP
PROMPT =========================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE enrollment_audit_seq
            START WITH 1
            INCREMENT BY 1
            NOCACHE
            NOCYCLE';

        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT_AUDIT_SEQ already exists. Reusing it.');
    END IF;
END;
/

-- =====================================================
-- 3. VERIFY AUDIT TABLE
-- =====================================================

PROMPT =========================================
PROMPT AUDIT TABLE STRUCTURE
PROMPT =========================================

DESC enrollment_audit;

-- =====================================================
-- 4. VERIFY AUDIT SEQUENCE
-- =====================================================

PROMPT =========================================
PROMPT AUDIT SEQUENCE DETAILS
PROMPT =========================================

SELECT sequence_name,
       min_value,
       increment_by,
       last_number
FROM user_sequences
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

-- =====================================================
-- 5. BASELINE 1 - GRADE MISMATCHES
-- =====================================================

PROMPT =========================================
PROMPT BASELINE 1 - GRADE MISMATCHES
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
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id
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
-- 6. BASELINE 2 - COURSE CAPACITY
-- =====================================================

PROMPT =========================================
PROMPT BASELINE 2 - COURSE CAPACITY CHECK
PROMPT =========================================

SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id,
         c.course_code,
         c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students;

-- =====================================================
-- 7. BASELINE 3 - STUDENT FORMATTING
-- =====================================================

PROMPT =========================================
PROMPT BASELINE 3 - STUDENT FORMATTING CHECK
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

PROMPT =========================================
PROMPT PHASE 0 SCRIPT COMPLETED
PROMPT =========================================
