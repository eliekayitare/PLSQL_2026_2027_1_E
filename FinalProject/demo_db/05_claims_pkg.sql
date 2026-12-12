-- =====================================================================
-- 05_claims_pkg.sql : the user ACTIONS and the BUSINESS RULES
--   PKG_CLAIMS : submit, assign, decide, approve_large, reopen, add_note,
--                my_claims, show_alerts
--   PKG_ADMIN  : activate / deactivate a user
-- Every action starts with pkg_security.check_access (role + active account).
-- Run AFTER 03_security_rules.sql (re-run 03 first: it now has clear_context).
--
-- BUSINESS RULES and their error codes (thresholds live in PKG_RULES):
--   R1 incident date not in the future            ORA-20013
--   R2 claim filed within 730 days of incident    ORA-20014
--   R3 amount > 0 (ORA-20011) and <= 50,000 (ORA-20012)
--   R4 paid amount cannot exceed claimed amount   ORA-20015
--   R5 payouts above 1,000 need a manager         ORA-20016
--   R6 a closed claim cannot be changed           ORA-20017
--   R7 inactive / wrong role (in PKG_SECURITY)    ORA-20001 / 20002
--   R8 officer must be active and < 50 open claims ORA-20018
--   other: 20019 claim not found, 20021 unknown airport, 20023 reason needed,
--          20024 claim not closed, 20026 amount needed, 20028 unknown decision,
--          20029 not an officer, 20030 bad Y/N, 20031 cannot deactivate yourself
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- who may assign claims (new action)
INSERT INTO role_permissions SELECT 1, 'ASSIGN_CLAIM' FROM dual
 WHERE NOT EXISTS (SELECT 1 FROM role_permissions WHERE role_id = 1 AND action_code = 'ASSIGN_CLAIM');
INSERT INTO role_permissions SELECT 3, 'ASSIGN_CLAIM' FROM dual
 WHERE NOT EXISTS (SELECT 1 FROM role_permissions WHERE role_id = 3 AND action_code = 'ASSIGN_CLAIM');
COMMIT;

-- numbers for claims created in the app (the file's claims keep their own numbers)
BEGIN
  EXECUTE IMMEDIATE 'CREATE SEQUENCE seq_app_claim START WITH 1 NOCACHE';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE <> -955 THEN RAISE; END IF;      -- -955 = already exists, fine
END;
/

CREATE OR REPLACE PACKAGE pkg_claims AS
  -- Read by the closed-claim lock trigger.
  FUNCTION is_reopening RETURN BOOLEAN;

  PROCEDURE submit_claim (p_user_id       IN NUMBER,
                          p_airport_code  IN VARCHAR2,
                          p_incident_date IN DATE,
                          p_amount        IN NUMBER,
                          p_airline_id    IN NUMBER DEFAULT NULL,
                          p_type_id       IN NUMBER DEFAULT NULL,
                          p_site_id       IN NUMBER DEFAULT NULL,
                          p_item_cat_id   IN NUMBER DEFAULT NULL);

  PROCEDURE submit_claim_with_id (p_user_id       IN NUMBER,
                                  p_airport_code  IN VARCHAR2,
                                  p_incident_date IN DATE,
                                  p_amount        IN NUMBER,
                                  p_claim_id      OUT NUMBER,
                                  p_airline_id    IN NUMBER DEFAULT NULL,
                                  p_type_id       IN NUMBER DEFAULT NULL,
                                  p_site_id       IN NUMBER DEFAULT NULL,
                                  p_item_cat_id   IN NUMBER DEFAULT NULL);

  PROCEDURE assign_claim  (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_officer_id IN NUMBER);

  -- p_decision = APPROVE | DENY | SETTLE   (SETTLE needs p_amount)
  PROCEDURE decide_claim  (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_decision IN VARCHAR2,
                           p_amount IN NUMBER DEFAULT NULL, p_reason IN VARCHAR2 DEFAULT NULL);

  -- manager only: pay out more than the officer limit
  PROCEDURE approve_large (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_amount IN NUMBER,
                           p_reason IN VARCHAR2 DEFAULT NULL);

  PROCEDURE reopen_claim  (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_reason IN VARCHAR2);
  PROCEDURE add_note      (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_text IN VARCHAR2);

  PROCEDURE my_claims     (p_user_id IN NUMBER);   -- a passenger sees ONLY their own claims
  PROCEDURE show_alerts   (p_user_id IN NUMBER);   -- unread alerts

END pkg_claims;
/

CREATE OR REPLACE PACKAGE BODY pkg_claims AS
  g_reopening BOOLEAN := FALSE;

  FUNCTION is_reopening RETURN BOOLEAN IS
  BEGIN
    RETURN g_reopening;
  END is_reopening;

  ---------------------------------------------------------------
  -- private helpers
  ---------------------------------------------------------------
  FUNCTION money (p_n IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p_n, 'FM999,999,990.00');
  END money;

  FUNCTION is_final (p_status_id IN NUMBER) RETURN BOOLEAN IS
    v_final claim_statuses.is_final%TYPE;
  BEGIN
    SELECT is_final INTO v_final FROM claim_statuses WHERE status_id = p_status_id;
    RETURN v_final = 'Y';
  END is_final;

  FUNCTION status_name (p_status_id IN NUMBER) RETURN VARCHAR2 IS
    v_name claim_statuses.status_name%TYPE;
  BEGIN
    SELECT status_name INTO v_name FROM claim_statuses WHERE status_id = p_status_id;
    RETURN v_name;
  END status_name;

  -- reads one claim and locks the row so two people cannot change it at once
  FUNCTION lock_claim (p_claim_id IN NUMBER) RETURN claims%ROWTYPE IS
    v_claim claims%ROWTYPE;
  BEGIN
    SELECT * INTO v_claim FROM claims WHERE claim_id = p_claim_id FOR UPDATE;
    RETURN v_claim;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20019, 'Claim ' || NVL(TO_CHAR(p_claim_id),'(none)') || ' does not exist.');
  END lock_claim;

  PROCEDURE stop_if_closed (p_claim IN claims%ROWTYPE) IS
  BEGIN
    IF is_final(p_claim.status_id) THEN
      RAISE_APPLICATION_ERROR(-20017, 'Claim ' || p_claim.claim_number ||
        ' is closed and cannot be changed (rule R6). Only an admin can reopen it.');
    END IF;
  END stop_if_closed;

  -- Officers may act only on claims assigned to their authenticated app user.
  -- check_access has already bound p_user_id to the Oracle session identity.
  PROCEDURE require_assigned_officer (p_user_id IN NUMBER, p_claim IN claims%ROWTYPE) IS
    v_role roles.role_name%TYPE;
  BEGIN
    SELECT r.role_name INTO v_role
      FROM app_users u JOIN roles r ON r.role_id=u.role_id
     WHERE u.user_id=p_user_id;
    IF v_role <> 'OFFICER' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Only an officer may perform this claim action.');
    END IF;
    IF NVL(p_claim.assigned_officer,-1) <> p_user_id THEN
      RAISE_APPLICATION_ERROR(-20033,
        'Claim '||p_claim.claim_number||' is not assigned to the authenticated officer.');
    END IF;
  END require_assigned_officer;

  ---------------------------------------------------------------
  -- submit_claim : a passenger files a claim (rules R1, R2, R3)
  ---------------------------------------------------------------
  PROCEDURE submit_claim (p_user_id       IN NUMBER,
                          p_airport_code  IN VARCHAR2,
                          p_incident_date IN DATE,
                          p_amount        IN NUMBER,
                          p_airline_id    IN NUMBER DEFAULT NULL,
                          p_type_id       IN NUMBER DEFAULT NULL,
                          p_site_id       IN NUMBER DEFAULT NULL,
                          p_item_cat_id   IN NUMBER DEFAULT NULL) IS
    v_claim_id NUMBER;
  BEGIN
    submit_claim_with_id(p_user_id, p_airport_code, p_incident_date, p_amount,
                         v_claim_id, p_airline_id, p_type_id, p_site_id, p_item_cat_id);
  END submit_claim;

  PROCEDURE submit_claim_with_id (p_user_id       IN NUMBER,
                                  p_airport_code  IN VARCHAR2,
                                  p_incident_date IN DATE,
                                  p_amount        IN NUMBER,
                                  p_claim_id      OUT NUMBER,
                                  p_airline_id    IN NUMBER DEFAULT NULL,
                                  p_type_id       IN NUMBER DEFAULT NULL,
                                  p_site_id       IN NUMBER DEFAULT NULL,
                                  p_item_cat_id   IN NUMBER DEFAULT NULL) IS
    v_airport  airports.airport_code%TYPE;
    v_number   claims.claim_number%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'SUBMIT_CLAIM');

    -- R3: amount
    IF p_amount IS NULL OR p_amount <= 0 THEN
      RAISE_APPLICATION_ERROR(-20011, 'Claim amount must be greater than 0 (rule R3).');
    END IF;
    IF p_amount > pkg_rules.c_max_claim_amount THEN
      RAISE_APPLICATION_ERROR(-20012, 'Claim amount ' || money(p_amount) || ' is above the maximum of ' ||
                              money(pkg_rules.c_max_claim_amount) || ' (rule R3).');
    END IF;

    -- R1: incident date
    IF p_incident_date IS NULL OR p_incident_date > TRUNC(SYSDATE) THEN
      RAISE_APPLICATION_ERROR(-20013, 'The incident date cannot be empty or in the future (rule R1).');
    END IF;

    -- R2: filing window
    IF TRUNC(SYSDATE) - TRUNC(p_incident_date) > pkg_rules.c_filing_window_days THEN
      RAISE_APPLICATION_ERROR(-20014, 'Claims must be filed within ' || pkg_rules.c_filing_window_days ||
                              ' days of the incident (rule R2). This incident was ' ||
                              (TRUNC(SYSDATE) - TRUNC(p_incident_date)) || ' days ago.');
    END IF;

    -- airport must exist
    BEGIN
      SELECT airport_code INTO v_airport FROM airports WHERE airport_code = UPPER(TRIM(p_airport_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20021, 'Unknown airport code: ' || NVL(p_airport_code,'(empty)') || '.');
    END;

    v_number := 'APP' || LPAD(seq_app_claim.NEXTVAL, 7, '0');

    INSERT INTO claims (claim_number, received_date, incident_date, airport_code, airline_id,
                        type_id, site_id, item_cat_id, claim_amount, status_id,
                        passenger_id, source)
    VALUES (v_number, TRUNC(SYSDATE), TRUNC(p_incident_date), v_airport, p_airline_id,
            p_type_id, p_site_id, p_item_cat_id, p_amount, 1,
            p_user_id, 'APP')
    RETURNING claim_id INTO p_claim_id;

    DBMS_OUTPUT.PUT_LINE('Claim saved (id ' || p_claim_id || ', number ' || v_number ||
                         '). Status: ' || status_name(1) || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END submit_claim_with_id;

  ---------------------------------------------------------------
  -- assign_claim : give a claim to an officer (rule R8)
  ---------------------------------------------------------------
  PROCEDURE assign_claim (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_officer_id IN NUMBER) IS
    v_claim  claims%ROWTYPE;
    v_active app_users.is_active%TYPE;
    v_role   roles.role_name%TYPE;
    v_name   app_users.username%TYPE;
    v_open   NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'ASSIGN_CLAIM');
    v_claim := lock_claim(p_claim_id);
    stop_if_closed(v_claim);

    BEGIN
      SELECT u.is_active, r.role_name, u.username
        INTO v_active, v_role, v_name
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = p_officer_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'User ' || NVL(TO_CHAR(p_officer_id),'(none)') || ' does not exist.');
    END;

    IF v_role <> 'OFFICER' THEN
      RAISE_APPLICATION_ERROR(-20029, 'User ' || v_name || ' is a ' || v_role || ', not an officer.');
    END IF;
    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20018, 'Officer ' || v_name || ' is inactive and cannot receive claims (rule R8).');
    END IF;

    SELECT COUNT(*) INTO v_open
      FROM claims c JOIN claim_statuses s ON s.status_id = c.status_id
     WHERE c.assigned_officer = p_officer_id AND s.is_final = 'N';
    IF v_open >= pkg_rules.c_max_open_per_officer THEN
      RAISE_APPLICATION_ERROR(-20018, 'Officer ' || v_name || ' already has ' || v_open ||
        ' open claims; the maximum is ' || pkg_rules.c_max_open_per_officer || ' (rule R8).');
    END IF;

    UPDATE claims
       SET assigned_officer = p_officer_id,
           status_id = CASE WHEN status_id IN (1, 9) THEN 2 ELSE status_id END
     WHERE claim_id = p_claim_id;

    pkg_audit.log_action('ASSIGN', 'CLAIMS', TO_CHAR(p_claim_id), 'ASSIGNED_OFFICER',
                            TO_CHAR(v_claim.assigned_officer), TO_CHAR(p_officer_id), 'Assigned to ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Claim ' || v_claim.claim_number || ' assigned to ' || v_name || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END assign_claim;

  ---------------------------------------------------------------
  -- decide_claim : officer approves, denies or settles (rules R4, R5, R6)
  ---------------------------------------------------------------
  PROCEDURE decide_claim (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_decision IN VARCHAR2,
                          p_amount IN NUMBER DEFAULT NULL, p_reason IN VARCHAR2 DEFAULT NULL) IS
    v_claim  claims%ROWTYPE;
    v_status NUMBER;
    v_paid   NUMBER;
    v_disp   VARCHAR2(40);
    v_action VARCHAR2(10);
  BEGIN
    pkg_security.check_access(p_user_id, 'DECIDE_CLAIM');
    v_claim := lock_claim(p_claim_id);
    stop_if_closed(v_claim);                                   -- R6
    require_assigned_officer(p_user_id, v_claim);

    CASE UPPER(TRIM(p_decision))
      WHEN 'APPROVE' THEN
        v_status := 3;  v_paid := v_claim.claim_amount;  v_disp := 'Approve in Full';  v_action := 'APPROVE';
      WHEN 'DENY' THEN
        v_status := 5;  v_paid := 0;                     v_disp := 'Deny';             v_action := 'DENY';
      WHEN 'SETTLE' THEN
        IF p_amount IS NULL OR p_amount < 0 THEN
          RAISE_APPLICATION_ERROR(-20026, 'A settlement amount of 0 or more is required.');
        END IF;
        v_status := 4;  v_paid := p_amount;              v_disp := 'Settle';           v_action := 'SETTLE';
      ELSE
        RAISE_APPLICATION_ERROR(-20028, 'Unknown decision "' || p_decision || '". Use APPROVE, DENY or SETTLE.');
    END CASE;

    -- R4: never pay more than was claimed
    IF v_paid > v_claim.claim_amount THEN
      RAISE_APPLICATION_ERROR(-20015, 'Settlement ' || money(v_paid) || ' is more than the claimed amount ' ||
                              money(v_claim.claim_amount) || ' (rule R4).');
    END IF;

    -- R5: big payouts need a manager
    IF v_paid > pkg_rules.c_manager_approval_limit THEN
      RAISE_APPLICATION_ERROR(-20016, 'Payout ' || money(v_paid) || ' is above the officer limit of ' ||
                              money(pkg_rules.c_manager_approval_limit) ||
                              '. A manager must approve it (rule R5).');
    END IF;

    UPDATE claims
       SET status_id = v_status, close_amount = v_paid, disposition = v_disp,
           assigned_officer = NVL(assigned_officer, p_user_id)
     WHERE claim_id = p_claim_id;

    pkg_audit.log_action(v_action, 'CLAIMS', TO_CHAR(p_claim_id), 'STATUS_ID',
                            TO_CHAR(v_claim.status_id), TO_CHAR(v_status), p_reason);
    DBMS_OUTPUT.PUT_LINE('Claim ' || v_claim.claim_number || ' ' || LOWER(v_action) || ' by ' ||
                         pkg_security.current_username || '. Paid ' || money(v_paid) ||
                         '. Status: ' || status_name(v_status) || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END decide_claim;

  ---------------------------------------------------------------
  -- approve_large : manager pays more than the officer limit (R4, R6)
  ---------------------------------------------------------------
  PROCEDURE approve_large (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_amount IN NUMBER,
                           p_reason IN VARCHAR2 DEFAULT NULL) IS
    v_claim  claims%ROWTYPE;
    v_status NUMBER;
    v_disp   VARCHAR2(40);
  BEGIN
    pkg_security.check_access(p_user_id, 'APPROVE_LARGE');
    v_claim := lock_claim(p_claim_id);
    stop_if_closed(v_claim);

    IF p_amount IS NULL OR p_amount < 0 THEN
      RAISE_APPLICATION_ERROR(-20026, 'A payout amount of 0 or more is required.');
    END IF;
    IF p_amount > v_claim.claim_amount THEN
      RAISE_APPLICATION_ERROR(-20015, 'Settlement ' || money(p_amount) || ' is more than the claimed amount ' ||
                              money(v_claim.claim_amount) || ' (rule R4).');
    END IF;

    IF p_amount = v_claim.claim_amount THEN
      v_status := 3;  v_disp := 'Approve in Full';
    ELSE
      v_status := 4;  v_disp := 'Settle';
    END IF;

    UPDATE claims
       SET status_id = v_status, close_amount = p_amount, disposition = v_disp
     WHERE claim_id = p_claim_id;

    pkg_audit.log_action('APPROVE', 'CLAIMS', TO_CHAR(p_claim_id), 'STATUS_ID',
                            TO_CHAR(v_claim.status_id), TO_CHAR(v_status),
                            NVL(p_reason, 'Manager approval of a large payout'));
    DBMS_OUTPUT.PUT_LINE('Claim ' || v_claim.claim_number || ' approved by manager ' ||
                         pkg_security.current_username || '. Paid ' || money(p_amount) ||
                         '. Status: ' || status_name(v_status) || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END approve_large;

  ---------------------------------------------------------------
  -- reopen_claim : admin only, a reason is required (R6 exception)
  ---------------------------------------------------------------
  PROCEDURE reopen_claim (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_reason IN VARCHAR2) IS
    v_claim claims%ROWTYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'REOPEN_CLAIM');
    v_claim := lock_claim(p_claim_id);

    IF NOT is_final(v_claim.status_id) THEN
      RAISE_APPLICATION_ERROR(-20024, 'Claim ' || v_claim.claim_number || ' is not closed, so it cannot be reopened.');
    END IF;
    IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN
      RAISE_APPLICATION_ERROR(-20023, 'A reason of at least 5 characters is required to reopen a claim (rule R6).');
    END IF;

    g_reopening := TRUE;                      -- lets the closed-claim lock trigger step aside, once
    UPDATE claims SET status_id = 2 WHERE claim_id = p_claim_id;
    g_reopening := FALSE;

    pkg_audit.log_action('REOPEN', 'CLAIMS', TO_CHAR(p_claim_id), 'STATUS_ID',
                            TO_CHAR(v_claim.status_id), '2', p_reason);
    DBMS_OUTPUT.PUT_LINE('Claim ' || v_claim.claim_number || ' reopened. Status: ' || status_name(2) || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      g_reopening := FALSE;
      pkg_security.clear_context;
      RAISE;
  END reopen_claim;

  ---------------------------------------------------------------
  -- add_note : officer writes a note on an open claim
  ---------------------------------------------------------------
  PROCEDURE add_note (p_user_id IN NUMBER, p_claim_id IN NUMBER, p_text IN VARCHAR2) IS
    v_claim claims%ROWTYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'ADD_NOTE');
    v_claim := lock_claim(p_claim_id);
    stop_if_closed(v_claim);
    require_assigned_officer(p_user_id, v_claim);
    IF p_text IS NULL OR LENGTH(TRIM(p_text)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20023, 'The note cannot be empty.');
    END IF;
    INSERT INTO claim_notes (claim_id, author_id, note_text) VALUES (p_claim_id, p_user_id, SUBSTR(p_text,1,1000));
    DBMS_OUTPUT.PUT_LINE('Note added to claim ' || v_claim.claim_number || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END add_note;

  ---------------------------------------------------------------
  -- my_claims : a passenger lists their OWN claims (cursor with a parameter)
  ---------------------------------------------------------------
  PROCEDURE my_claims (p_user_id IN NUMBER) IS
    CURSOR c_mine (p_id NUMBER) IS
      SELECT c.claim_number, c.received_date, c.airport_code, c.claim_amount,
             c.close_amount, s.status_name
        FROM claims c JOIN claim_statuses s ON s.status_id = c.status_id
       WHERE c.passenger_id = p_id
       ORDER BY c.claim_id DESC
       FETCH FIRST 20 ROWS ONLY;
    n NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_OWN_CLAIMS');
    DBMS_OUTPUT.PUT_LINE(RPAD('CLAIM',12) || RPAD('RECEIVED',13) || RPAD('AIRPORT',9) ||
                         LPAD('CLAIMED',12) || LPAD('PAID',12) || '  STATUS');
    FOR r IN c_mine(p_user_id) LOOP
      n := n + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.claim_number,12) || RPAD(TO_CHAR(r.received_date,'DD-MON-YYYY'),13) ||
                           RPAD(r.airport_code,9) || LPAD(money(r.claim_amount),12) ||
                           LPAD(NVL(money(r.close_amount),'-'),12) || '  ' || r.status_name);
    END LOOP;
    IF n = 0 THEN DBMS_OUTPUT.PUT_LINE('You have no claims yet.'); END IF;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END my_claims;

  ---------------------------------------------------------------
  -- show_alerts : unread alerts for staff
  ---------------------------------------------------------------
  PROCEDURE show_alerts (p_user_id IN NUMBER) IS
    CURSOR c_alerts IS
      SELECT alert_id, alert_type, severity, airport_code, message, created_at
        FROM alerts WHERE is_read = 'N'
       ORDER BY alert_id DESC FETCH FIRST 20 ROWS ONLY;
    n NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_ANALYTICS');
    FOR r IN c_alerts LOOP
      n := n + 1;
      DBMS_OUTPUT.PUT_LINE('#' || r.alert_id || ' [' || r.severity || '] ' || r.alert_type || ' ' ||
                           NVL(r.airport_code,'') || ' - ' || r.message);
    END LOOP;
    IF n = 0 THEN DBMS_OUTPUT.PUT_LINE('No unread alerts.'); END IF;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END show_alerts;

END pkg_claims;
/
SHOW ERRORS

-- =====================================================================
-- PKG_ADMIN : user management (admin only)
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE set_user_active (p_user_id IN NUMBER, p_target_id IN NUMBER, p_active IN VARCHAR2);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS
  PROCEDURE set_user_active (p_user_id IN NUMBER, p_target_id IN NUMBER, p_active IN VARCHAR2) IS
    v_name app_users.username%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'MANAGE_USERS');
    IF p_active IS NULL OR p_active NOT IN ('Y','N') THEN
      RAISE_APPLICATION_ERROR(-20030, 'Active flag must be Y or N.');
    END IF;
    IF p_target_id = p_user_id AND p_active = 'N' THEN
      RAISE_APPLICATION_ERROR(-20031, 'You cannot deactivate your own account.');
    END IF;

    UPDATE app_users SET is_active = p_active WHERE user_id = p_target_id
    RETURNING username INTO v_name;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || NVL(TO_CHAR(p_target_id),'(none)') || ' does not exist.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('User ' || v_name || ' is now ' || CASE p_active WHEN 'Y' THEN 'ACTIVE' ELSE 'INACTIVE' END || '.');
    COMMIT;
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.clear_context;
      RAISE;
  END set_user_active;
END pkg_admin;
/
SHOW ERRORS
