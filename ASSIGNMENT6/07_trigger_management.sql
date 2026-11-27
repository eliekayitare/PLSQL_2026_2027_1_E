--package : Trigger_management
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- ========================================== 

-- trigger management script for the database administrator (phase 5.2).
-- run after the go-live test.
-- ALTER TRIGGER is a DDL statement and commits the current transaction.
-- make sure no uncommitted work is pending before running this script.

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

COLUMN trigger_name FORMAT A32
COLUMN table_name FORMAT A14
COLUMN trigger_type FORMAT A18
COLUMN triggering_event FORMAT A32
COLUMN object_name FORMAT A28
COLUMN object_type FORMAT A15
COLUMN object_status FORMAT A14
COLUMN trigger_status FORMAT A14

-- 1. Display all project triggers and their details

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM   user_triggers
WHERE  LOWER(trigger_name) LIKE 'trg\_%' ESCAPE '\'
ORDER BY table_name, trigger_name;


-- 2. Disable the audit trigger and verify that no audit row is written

ALTER TRIGGER trg_enrollments_audit DISABLE;

VARIABLE b_aud NUMBER

BEGIN
    SELECT COUNT(*)
    INTO   :b_aud
    FROM   enrollment_audit;
END;
/

-- Update an existing enrollment that has a score.
-- The audit trigger is disabled, so no new audit row should be created.

UPDATE enrollments
SET    score = score
WHERE  enrollment_id = (
    SELECT MIN(enrollment_id)
    FROM   enrollments
    WHERE  score IS NOT NULL
);

SELECT :b_aud AS audit_rows_before,
       COUNT(*) AS audit_rows_after,
       CASE
           WHEN COUNT(*) = :b_aud
           THEN 'PASS - no audit row was written'
           ELSE 'FAIL - an audit row was written'
       END AS result
FROM   enrollment_audit;

ROLLBACK;

-- Enable the audit trigger again

ALTER TRIGGER trg_enrollments_audit ENABLE;


-- 3. Check the validity of all project triggers and the support package

SELECT o.object_name,
       o.object_type,
       o.status AS object_status,
       t.status AS trigger_status
FROM   user_objects o
       LEFT JOIN user_triggers t
       ON t.trigger_name = o.object_name
WHERE  (o.object_type = 'TRIGGER'
        AND LOWER(o.object_name) LIKE 'trg\_%' ESCAPE '\')
OR     (LOWER(o.object_name) = 'trg_support_pkg'
        AND o.object_type IN ('PACKAGE', 'PACKAGE BODY'))
ORDER BY o.object_type, o.object_name;


-- 4. Run the three baseline queries from Phase 0 again.


-- Query 1: Check for grade mismatches

COLUMN student_name FORMAT A25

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
       JOIN students s ON s.student_id = e.student_id
       JOIN courses c ON c.course_id = e.course_id
WHERE  e.score IS NOT NULL
AND    NVL(e.grade, '-') <>
       CASE
           WHEN e.score >= 90 THEN 'A'
           WHEN e.score >= 80 THEN 'B'
           WHEN e.score >= 70 THEN 'C'
           WHEN e.score >= 60 THEN 'D'
           ELSE 'F'
       END
ORDER BY e.enrollment_id;


-- Query 2: Check whether active enrollments exceed course capacity

SELECT c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
       JOIN enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;


-- Query 3: Check student name and email formatting

SELECT student_id,
       first_name,
       last_name,
       email
FROM   students
WHERE  email <> LOWER(email)
OR     first_name <> INITCAP(first_name)
OR     last_name <> INITCAP(last_name)
ORDER BY student_id; 

In this phase, I created a trigger management script for the database administrator. First, the script displays all project triggers and their status. Next, it temporarily disables the enrollment audit trigger and checks whether an enrollment update creates an audit record. After the test, the trigger is enabled again. The script also checks whether the triggers and support package are valid. Finally, it runs the three baseline queries from Phase 0 again to check grade accuracy, course capacity, and student information formatting.