-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/01_setup_and_baseline.sql (Phase 0.1)

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit CASCADE CONSTRAINTS';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -942 THEN
            RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -2289 THEN
            RAISE;
        END IF;
END;
/

CREATE TABLE enrollment_audit (
    audit_id       NUMBER          CONSTRAINT pk_enrollment_audit PRIMARY KEY,
    enrollment_id  NUMBER          NOT NULL,
    student_id     NUMBER          NOT NULL,
    course_id      NUMBER          NOT NULL,
    action         CHAR(1)         NOT NULL
                                   CONSTRAINT chk_enrollment_audit_action
                                   CHECK (action IN ('I', 'U', 'D')),
    old_status     VARCHAR2(20),
    new_status     VARCHAR2(20),
    old_score      NUMBER(5,2),
    new_score      NUMBER(5,2),
    old_grade      VARCHAR2(2),
    new_grade      VARCHAR2(2),
    changed_by     VARCHAR2(30)    DEFAULT USER NOT NULL,
    changed_at     TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;
/


-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- Phase 0.2 Query 1: Grade Mismatches
SELECT e.enrollment_id,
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
FROM   enrollments e
JOIN   students s
       ON s.student_id = e.student_id
JOIN   courses c
       ON c.course_id = e.course_id
WHERE  e.score IS NOT NULL
  AND  (
           e.grade IS NULL
        OR e.grade <> CASE
                          WHEN e.score >= 90 THEN 'A'
                          WHEN e.score >= 80 THEN 'B'
                          WHEN e.score >= 70 THEN 'C'
                          WHEN e.score >= 60 THEN 'D'
                          ELSE 'F'
                      END
       )
ORDER  BY e.enrollment_id;

-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- Phase 0.2 Query 2: Capacity Check
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments
FROM   courses c
JOIN   enrollments e
       ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP  BY c.course_id,
          c.course_code,
          c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER  BY c.course_code;

-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- Phase 0.2 Query 3: Formatting Check
SELECT student_id,
       first_name,
       last_name,
       CASE WHEN first_name <> INITCAP(first_name) THEN 'Y' ELSE 'N' END AS bad_first_name_case,
       CASE WHEN last_name <> INITCAP(last_name) THEN 'Y' ELSE 'N' END   AS bad_last_name_case
FROM   students
WHERE  first_name <> INITCAP(first_name)
   OR  last_name  <> INITCAP(last_name)
ORDER  BY student_id;

