-- ==========================================================
-- V3__business_rules.sql
-- Business Rules & Validation Procedures
-- ==========================================================

-- 1. Procedure to securely record an Activity
CREATE OR REPLACE PROCEDURE sp_record_activity(
    p_user_id UUID,
    p_child_id UUID,
    p_activity_id UUID,
    p_goal_id UUID, -- Can be NULL
    p_activity_date DATE,
    p_status VARCHAR,
    p_notes TEXT
) AS $$
BEGIN
    -- RULE 1: User must be active
    PERFORM sec_check_user_active(p_user_id);

    -- RULE 2: If the user is a Caregiver, they MUST be assigned to this child
    -- (We only check this if they are NOT an Admin)
    BEGIN
        PERFORM sec_check_user_role(p_user_id, 'ADMIN');
    EXCEPTION WHEN OTHERS THEN
        -- If they are not an Admin, enforce the caregiver assignment rule
        PERFORM sec_check_caregiver_assignment(p_user_id, p_child_id);
    END;

    -- RULE 3: Activity date cannot be in the future
    IF p_activity_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Business Rule Error: Activity date (%) cannot be in the future.', p_activity_date;
    END IF;

    -- RULE 4: If a goal is provided, it MUST belong to the same child
    IF p_goal_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM support_goal WHERE goal_id = p_goal_id AND child_id = p_child_id) THEN
            RAISE EXCEPTION 'Business Rule Error: The selected Goal does not belong to this Child.';
        END IF;
    END IF;

    -- RULE 5: Status must be valid
    IF p_status NOT IN ('COMPLETED', 'PARTIAL', 'MISSED') THEN
        RAISE EXCEPTION 'Business Rule Error: Invalid status (%). Must be COMPLETED, PARTIAL, or MISSED.', p_status;
    END IF;

    -- If all rules pass, insert the record
    INSERT INTO activity_record (
        child_id, activity_id, goal_id, recorded_by, activity_date, status, notes
    ) VALUES (
        p_child_id, p_activity_id, p_goal_id, p_user_id, p_activity_date, p_status, p_notes
    );

    RAISE NOTICE 'Success: Activity recorded successfully.';

EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Failed to record activity: %', SQLERRM;
END;
$$ LANGUAGE plpgsql;