-- ==========================================================
-- V8__fix_audit_trigger.sql (Final Master Version)
-- ==========================================================

CREATE OR REPLACE FUNCTION trg_fn_audit_log()
RETURNS TRIGGER AS $$
DECLARE
    v_user_id UUID;
    v_old_data JSONB;
    v_new_data JSONB;
    v_record_id UUID;
    v_id_json JSONB;
BEGIN
    -- Get the application user ID (or NULL if not set)
    BEGIN
        v_user_id := current_setting('app.current_user_id', true)::UUID;
    EXCEPTION WHEN OTHERS THEN
        v_user_id := NULL;
    END;

    -- Capture the data
    IF (TG_OP = 'DELETE') THEN
        v_old_data := to_jsonb(OLD);
        v_new_data := NULL;
        v_id_json := v_old_data;
    ELSIF (TG_OP = 'UPDATE') THEN
        v_old_data := to_jsonb(OLD);
        v_new_data := to_jsonb(NEW);
        v_id_json := v_new_data;
    ELSIF (TG_OP = 'INSERT') THEN
        v_old_data := NULL;
        v_new_data := to_jsonb(NEW);
        v_id_json := v_new_data;
    END IF;

    -- DYNAMIC ID LOOKUP
    -- Try to get the standard table_id first.
    v_record_id := (v_id_json ->> (TG_TABLE_NAME || '_id'))::UUID;

    -- If it was NULL (e.g., support_goal doesn't have support_goal_id), try specific overrides.
    IF v_record_id IS NULL THEN
        IF TG_TABLE_NAME = 'support_goal' THEN
            v_record_id := (v_id_json ->> 'goal_id')::UUID;
        ELSIF TG_TABLE_NAME = 'activity_record' THEN
            v_record_id := (v_id_json ->> 'record_id')::UUID;
        ELSIF TG_TABLE_NAME = 'activity_catalogue' THEN
            v_record_id := (v_id_json ->> 'activity_id')::UUID;
        ELSIF TG_TABLE_NAME = 'caregiver_assignment' THEN
            v_record_id := (v_id_json ->> 'assignment_id')::UUID;
        END IF;
    END IF;

    -- Insert into audit_event table
    INSERT INTO audit_event (
        table_name, action_type, record_id, changed_by, old_data, new_data
    ) VALUES (
        TG_TABLE_NAME,
        TG_OP,
        v_record_id,
        v_user_id,
        v_old_data,
        v_new_data
    );

    IF (TG_OP = 'DELETE') THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;