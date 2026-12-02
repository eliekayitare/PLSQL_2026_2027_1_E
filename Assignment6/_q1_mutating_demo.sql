-- =====================================================================
-- FILE   : _q1_mutating_demo.sql 
-- PURPOSE: Demonstrate the ORA-04091 mutating-table error for README
--          Question 1.  Create a BAD row-level version of the capacity
--          check, run an INSERT...SELECT, screenshot the error, then
--          DROP the bad trigger so the good statement-level one is
--          the only capacity enforcer again.
-- AUTHOR : Hornella Murerwa | ID: 28229
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- Step 1 : create the BAD row-level capacity trigger.
--          (It queries ENROLLMENTS from a row-level trigger on
--          ENROLLMENTS, which is exactly what Oracle forbids.)
CREATE OR REPLACE TRIGGER trg_enrollments_capacity_bad
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    v_cnt   NUMBER;
    v_max   NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM   enrollments                        -- <-- mutating table!
    WHERE  course_id = :NEW.course_id
    AND    status    = 'Active';

    SELECT max_students INTO v_max
    FROM   courses WHERE course_id = :NEW.course_id;

    IF v_cnt + 1 > v_max THEN
        RAISE_APPLICATION_ERROR(-20903, 'bad row-level capacity check');
    END IF;
END;
/
SHOW ERRORS

-- Step 2 : an INSERT ... SELECT that will trigger ORA-04091.
--          We insert rows where the student isn't already in the course
--          so trg_enrollments_before_insert does not short-circuit.
PROMPT ==========================================================
PROMPT  Expected : ORA-04091 table LECTURER.ENROLLMENTS is mutating
PROMPT ==========================================================

INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
SELECT enrollment_seq.NEXTVAL, s.student_id, 103, 'Active'
FROM   students s
WHERE  s.student_id IN (1010, 1020)
AND NOT EXISTS (SELECT 1 FROM enrollments e
                WHERE  e.student_id = s.student_id
                AND    e.course_id  = 103);

-- Step 3 : rollback and drop the bad trigger so only the good
--          statement-level one remains.
ROLLBACK;
DROP TRIGGER trg_enrollments_capacity_bad;

PROMPT ==========================================================
PROMPT  Bad trigger dropped.  trg_enrollments_capacity
PROMPT  (statement-level) is the one enforcing R4.
PROMPT ==========================================================
