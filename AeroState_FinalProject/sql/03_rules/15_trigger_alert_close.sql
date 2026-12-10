-- =====================================================================
-- AeroState: 15_trigger_alert_close.sql   (run as AEROSTATE)
-- Trigger T2: enforces rule R5 on closing an alert.
--
-- EVENT   : an alert goes from OPEN to CLOSED
-- ACTION  : blocks it unless (a) the acting user is an ACTIVE Operations
--           Controller and (b) a written action note is given.
--           If allowed, it fills closed_by and closed_at itself, so nobody
--           can close an alert in another person's name.
-- WHO ACTS: aerostate_security.current_app_user, which check_access sets.
--           A plain UPDATE typed in SQL Developer therefore fails too.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_alerts_close_rule
BEFORE UPDATE OF status
ON alerts
FOR EACH ROW
WHEN (NEW.status = 'CLOSED' AND OLD.status = 'OPEN')   -- only the closing event
DECLARE
  l_user_id users.user_id%TYPE;
  l_role    roles.role_name%TYPE;
BEGIN
  -- Find the acting user's id and role (active accounts only)
  BEGIN
    SELECT u.user_id, r.role_name
    INTO   l_user_id, l_role
    FROM   users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = aerostate_security.current_app_user
    AND    u.status   = 'ACTIVE';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      l_role := NULL;             -- not an application user, or inactive
  END;

  -- R5 (part 1): only a controller may close an alert
  IF l_role IS NULL OR l_role <> 'CONTROLLER' THEN
    RAISE_APPLICATION_ERROR(-20011,
      'Only an active Operations Controller can close an alert (rule R5).');
  END IF;

  -- R5 (part 2): a written note is required. TRIM turns blank spaces into NULL.
  IF TRIM(:NEW.action_note) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20010,
      'An alert cannot be closed without an action note (rule R5).');
  END IF;

  -- Fill who and when automatically (the table also requires them)
  :NEW.closed_by := l_user_id;
  :NEW.closed_at := SYSDATE;
END trg_alerts_close_rule;
/
SHOW ERRORS
