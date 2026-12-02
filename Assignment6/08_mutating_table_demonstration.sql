-- Step 1: Inspect the current TRG_ENROLLMENTS_BEFORE_INSERT trigger
-- Purpose: Review the existing trigger before temporarily modifying it
-- for the mutating-table demonstration.

SELECT line, text
FROM user_source
WHERE name = 'TRG_ENROLLMENTS_BEFORE_INSERT'
  AND type = 'TRIGGER'
ORDER BY line;

-- Current trigger inspected successfully.
-- It is a BEFORE INSERT FOR EACH ROW trigger.
-- It currently handles R2, R3 and R11.
-- Next: temporarily add the R4 capacity check
-- to demonstrate the ORA-04091 mutating-table error.



-- Test: Insert one enrollment using INSERT ... SELECT

INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id
)
SELECT
    3001,
    1010,
    103
FROM dual;