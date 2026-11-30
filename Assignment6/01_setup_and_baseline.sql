-- ===========================================
-- Table   : ENROLLMENT_AUDIT
-- Timing  : N/A
-- Level   : N/A
-- Events  : CREATE TABLE, ALTER TABLE, CREATE SEQUENCE
-- Rules   : Preparation for R7
-- Author  : SHEMA CEDRIC | ID: 29545
-- ===========================================


-- ===========================================
-- PHASE 0.1: CREATE ENROLLMENT_AUDIT TABLE
-- ===========================================

CREATE TABLE ENROLLMENT_AUDIT AS
SELECT
    CAST(NULL AS NUMBER) AS audit_id,
    enrollment_id,
    student_id,
    course_id,
    CAST(NULL AS CHAR(1)) AS action,
    status AS old_status,
    status AS new_status,
    score AS old_score,
    score AS new_score,
    grade AS old_grade,
    grade AS new_grade,
    CAST(NULL AS VARCHAR2(30)) AS changed_by,
    CAST(NULL AS TIMESTAMP) AS changed_at
FROM ENROLLMENTS
WHERE 1 = 0;


ALTER TABLE ENROLLMENT_AUDIT
ADD CONSTRAINT pk_enrollment_audit
PRIMARY KEY (audit_id);


ALTER TABLE ENROLLMENT_AUDIT
ADD CONSTRAINT chk_audit_action
CHECK (action IN ('I', 'U', 'D'));


ALTER TABLE ENROLLMENT_AUDIT
MODIFY action NOT NULL;

ALTER TABLE ENROLLMENT_AUDIT
MODIFY (
    changed_by DEFAULT USER,
    changed_at DEFAULT SYSTIMESTAMP
);


CREATE SEQUENCE ENROLLMENT_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;


-- ===========================================
-- PHASE 0.2: BASELINE QUERY 1
-- Purpose : Find grade mismatches
-- ===========================================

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
FROM ENROLLMENTS e
JOIN STUDENTS s
    ON e.student_id = s.student_id
JOIN COURSES c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
AND (
    e.score IS NULL
    OR e.grade <>
        CASE
            WHEN e.score >= 90 THEN 'A'
            WHEN e.score >= 80 THEN 'B'
            WHEN e.score >= 70 THEN 'C'
            WHEN e.score >= 60 THEN 'D'
            WHEN e.score IS NOT NULL THEN 'F'
            ELSE NULL
        END
)
ORDER BY e.enrollment_id;


-- ===========================================
-- PHASE 0.2: BASELINE QUERY 2
-- Purpose : Find courses exceeding capacity
-- ===========================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM COURSES c
JOIN ENROLLMENTS e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


-- ===========================================
-- PHASE 0.2: BASELINE QUERY 3
-- Purpose : Find incorrectly formatted students
-- ===========================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM STUDENTS
WHERE first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
   OR email <> LOWER(email)
ORDER BY student_id;


-- ===========================================
-- TESTING AND VERIFICATION
-- ===========================================

DESC ENROLLMENT_AUDIT;

SELECT COUNT(*) AS total_audit_records
FROM ENROLLMENT_AUDIT;


SELECT sequence_name
FROM USER_SEQUENCES
WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

SELECT
    constraint_name,
    constraint_type,
    status
FROM USER_CONSTRAINTS
WHERE table_name = 'ENROLLMENT_AUDIT';

SELECT COUNT(*) FROM ENROLLMENT_AUDIT;

DESC ENROLLMENT_AUDIT;

SELECT ENROLLMENT_AUDIT_SEQ.NEXTVAL FROM DUAL;

SELECT constraint_name, constraint_type, status
FROM USER_CONSTRAINTS
WHERE table_name = 'ENROLLMENT_AUDIT';
-- ============================================================
-- END OF PHASE 0
-- ============================================================