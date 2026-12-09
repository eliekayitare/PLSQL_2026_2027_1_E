-- ==========================================================
-- V4__audit_triggers.sql
-- Automatic Actions & Audit History
-- ==========================================================

-- 1. AUDIT TRIGGER FUNCTION
CREATE OR REPLACE FUNCTION trg_fn_audit_log()
RETURNS TRIGGER AS $$
DECLARE
    v_user_id UUID;
    v_old_data JSONB;
    v_new_data JSONB;
    v_record_id UUID;
BEGIN
    -- Get the application user ID (or NULL if not set)
    BEGIN
        v_user_id := current_setting('app.current_user_id', true)::UUID;
    EXCEPTION WHEN OTHERS THEN
        v_user_id := NULL;
    END;

    -- Capture the data and figure out the ID dynamically
    IF (TG_OP = 'DELETE') THEN
        v_old_data := to_jsonb(OLD);
        v_new_data := NULL;
        -- Dynamically get the primary key from the OLD row
        v_record_id := (v_old_data ->> (TG_TABLE_NAME || '_id'))::UUID;
    ELSIF (TG_OP = 'UPDATE') THEN
        v_old_data := to_jsonb(OLD);
        v_new_data := to_jsonb(NEW);
        -- Dynamically get the primary key from the NEW row
        v_record_id := (v_new_data ->> (TG_TABLE_NAME || '_id'))::UUID;
    ELSIF (TG_OP = 'INSERT') THEN
        v_old_data := NULL;
        v_new_data := to_jsonb(NEW);
        -- Dynamically get the primary key from the NEW row
        v_record_id := (v_new_data ->> (TG_TABLE_NAME || '_id'))::UUID;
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


-- 2. ATTACH AUDIT TRIGGERS TO TABLES
CREATE TRIGGER trg_audit_child
AFTER INSERT OR UPDATE OR DELETE ON child
FOR EACH ROW EXECUTE FUNCTION trg_fn_audit_log();

CREATE TRIGGER trg_audit_activity
AFTER INSERT OR UPDATE OR DELETE ON activity_record
FOR EACH ROW EXECUTE FUNCTION trg_fn_audit_log();

CREATE TRIGGER trg_audit_goal
AFTER INSERT OR UPDATE OR DELETE ON support_goal
FOR EACH ROW EXECUTE FUNCTION trg_fn_audit_log();

CREATE TRIGGER trg_audit_user
AFTER INSERT OR UPDATE OR DELETE ON app_user
FOR EACH ROW EXECUTE FUNCTION trg_fn_audit_log();


-- 3. AUTOMATIC VALIDATION TRIGGER
CREATE OR REPLACE FUNCTION trg_fn_check_caregiver_status()
RETURNS TRIGGER AS $$
DECLARE
    v_is_active BOOLEAN;
BEGIN
    SELECT is_active INTO v_is_active FROM app_user WHERE user_id = NEW.caregiver_id;
    
    IF v_is_active = FALSE THEN
        RAISE EXCEPTION 'Automatic Rule: Cannot assign an INACTIVE caregiver to a child.';
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_caregiver_active
BEFORE INSERT OR UPDATE ON caregiver_assignment
FOR EACH ROW EXECUTE FUNCTION trg_fn_check_caregiver_status();
