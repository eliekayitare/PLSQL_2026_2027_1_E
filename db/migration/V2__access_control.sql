-- ==========================================================
-- V2__access_control.sql
-- PL/pgSQL Access Control & Security
-- ==========================================================

-- 1. Check if a user account is active
CREATE OR REPLACE FUNCTION sec_check_user_active(p_user_id UUID)
RETURNS BOOLEAN AS $$
DECLARE
    v_is_active BOOLEAN;
BEGIN
    SELECT is_active INTO v_is_active
    FROM app_user
    WHERE user_id = p_user_id;

    IF v_is_active IS NULL THEN
        RAISE EXCEPTION 'Access Denied: User ID % does not exist.', p_user_id;
    ELSIF v_is_active = FALSE THEN
        RAISE EXCEPTION 'Access Denied: Account is inactive.';
    END IF;

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;


-- 2. Check if a Caregiver is assigned to a specific Child
CREATE OR REPLACE FUNCTION sec_check_caregiver_assignment(p_caregiver_id UUID, p_child_id UUID)
RETURNS BOOLEAN AS $$
DECLARE
    v_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM caregiver_assignment
    WHERE caregiver_id = p_caregiver_id 
      AND child_id = p_child_id 
      AND status = 'ACTIVE';

    IF v_count = 0 THEN
        RAISE EXCEPTION 'Access Denied: You are not assigned to this child.';
    END IF;

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;


-- 3. Master Role Check (Validates role before allowing action)
CREATE OR REPLACE FUNCTION sec_check_user_role(p_user_id UUID, p_required_role VARCHAR)
RETURNS BOOLEAN AS $$
DECLARE
    v_has_role INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_has_role
    FROM user_role ur
    JOIN role r ON ur.role_id = r.role_id
    WHERE ur.user_id = p_user_id 
      AND r.role_name = p_required_role;

    IF v_has_role = 0 THEN
        RAISE EXCEPTION 'Access Denied: Requires % role.', p_required_role;
    END IF;

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;