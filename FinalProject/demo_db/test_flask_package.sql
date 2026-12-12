-- TEST ONLY. Run as SLLPAS in the isolated SLLPAS_TEST PDB.
-- Defines a narrow web API: identity, role permission checks, ownership-filtered
-- claims, dashboard metrics, and read-only prediction data. No table grants.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET DEFINE OFF

DECLARE
  v_pdb VARCHAR2(128) := SYS_CONTEXT('USERENV', 'CON_NAME');
  v_service VARCHAR2(128) := UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME'));
  v_owner VARCHAR2(128) := SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA');
  v_accounts NUMBER;
BEGIN
  IF v_pdb <> 'SLLPAS_TEST' OR v_owner <> 'SLLPAS' OR v_service NOT LIKE '%SLLPAS_TEST%' THEN
    RAISE_APPLICATION_ERROR(-20991, 'TEST SAFETY STOP: connect as SLLPAS to SLLPAS_TEST.');
  END IF;
  SELECT COUNT(*) INTO v_accounts FROM all_users WHERE username IN
    ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE','SLLPAS_OFFICER_ONE',
     'SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO');
  IF v_accounts <> 7 THEN
    RAISE_APPLICATION_ERROR(-20993, 'Provision the seven test application logins before package setup.');
  END IF;
  FOR p IN (SELECT 'PKG_SECURITY' n FROM dual UNION ALL
            SELECT 'PKG_CLAIMS' FROM dual UNION ALL SELECT 'PKG_AUDIT' FROM dual UNION ALL
            SELECT 'PKG_RULES' FROM dual) LOOP
    DECLARE v_count NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_count FROM user_objects
       WHERE object_name=p.n AND object_type IN ('PACKAGE','PACKAGE BODY') AND status='VALID';
      IF v_count <> CASE WHEN p.n='PKG_RULES' THEN 1 ELSE 2 END THEN
        RAISE_APPLICATION_ERROR(-20992, 'Required valid package missing: ' || p.n);
      END IF;
    END;
  END LOOP;
  SELECT COUNT(*) INTO v_accounts FROM user_objects
   WHERE object_type='TRIGGER' AND status='VALID'
     AND object_name IN ('TRG_CLAIMS_LOCK','TRG_CLAIMS_AUDIT','TRG_USERS_AUDIT','TRG_CLAIMS_STATUS_DATES',
                         'TRG_CLAIMS_HOTSPOT','TRG_CLAIMS_HIGH_VALUE','TRG_CLAIMS_MANAGER_FLAG');
  IF v_accounts <> 7 THEN
    RAISE_APPLICATION_ERROR(-20996, 'Required business, claim-lock, or audit triggers are missing or invalid.');
  END IF;
END;
/

CREATE OR REPLACE PACKAGE pkg_web AUTHID DEFINER AS
  PROCEDURE get_identity(p_user_id OUT NUMBER, p_username OUT VARCHAR2,
                         p_full_name OUT VARCHAR2, p_role OUT VARCHAR2);
  PROCEDURE has_permission(p_user_id IN NUMBER, p_action IN VARCHAR2, p_allowed OUT CHAR);
  PROCEDURE list_claims(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR);
  PROCEDURE dashboard_stats(p_user_id IN NUMBER, p_records OUT NUMBER,
                            p_airports OUT NUMBER, p_claims OUT NUMBER);
  PROCEDURE get_predictions(p_user_id IN NUMBER, p_evaluations OUT SYS_REFCURSOR,
                            p_forecasts OUT SYS_REFCURSOR, p_alerts OUT SYS_REFCURSOR);
  PROCEDURE ai_query(p_user_id IN NUMBER, p_query_type IN VARCHAR2, p_rows OUT SYS_REFCURSOR);
END pkg_web;
/

CREATE OR REPLACE PACKAGE BODY pkg_web AS
  PROCEDURE resolve_identity(p_user_id OUT NUMBER, p_username OUT VARCHAR2,
                             p_full_name OUT VARCHAR2, p_role OUT VARCHAR2) IS
    v_active app_users.is_active%TYPE;
  BEGIN
    SELECT u.user_id, u.username, u.full_name, r.role_name, u.is_active
      INTO p_user_id, p_username, p_full_name, p_role, v_active
      FROM app_users u JOIN roles r ON r.role_id=u.role_id
     WHERE UTL_RAW.CAST_TO_RAW('SLLPAS_' || UPPER(u.username)) =
           UTL_RAW.CAST_TO_RAW(SYS_CONTEXT('USERENV','SESSION_USER'));
    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Application account is inactive.');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
      RAISE_APPLICATION_ERROR(-20003, 'Oracle login has no unique application account.');
  END;

  PROCEDURE get_identity(p_user_id OUT NUMBER, p_username OUT VARCHAR2,
                         p_full_name OUT VARCHAR2, p_role OUT VARCHAR2) IS
  BEGIN
    resolve_identity(p_user_id, p_username, p_full_name, p_role);
  END;

  PROCEDURE has_permission(p_user_id IN NUMBER, p_action IN VARCHAR2, p_allowed OUT CHAR) IS
    v_id NUMBER; v_username VARCHAR2(50); v_full_name VARCHAR2(100); v_role VARCHAR2(30);
  BEGIN
    p_allowed := 'N';
    resolve_identity(v_id, v_username, v_full_name, v_role);
    pkg_security.check_access(p_user_id, p_action);
    p_allowed := 'Y';
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN pkg_security.clear_context; p_allowed := 'N';
  END;

  PROCEDURE list_claims(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR) IS
    v_id NUMBER; v_username VARCHAR2(50); v_full_name VARCHAR2(100); v_role VARCHAR2(30);
  BEGIN
    resolve_identity(v_id, v_username, v_full_name, v_role);
    IF v_role='PASSENGER' THEN
      pkg_security.check_access(p_user_id, 'VIEW_OWN_CLAIMS');
      OPEN p_rows FOR
        SELECT * FROM (
          SELECT c.claim_number, c.received_date, c.airport_code, c.claim_amount,
                 c.close_amount, s.status_name, c.claim_id, c.passenger_id, c.assigned_officer
            FROM claims c JOIN claim_statuses s ON s.status_id=c.status_id
           WHERE c.passenger_id=v_id ORDER BY c.claim_id DESC
        ) WHERE ROWNUM <= 50;
    ELSIF v_role='OFFICER' THEN
      pkg_security.check_access(p_user_id, 'VIEW_CLAIMS');
      OPEN p_rows FOR
        SELECT * FROM (
          SELECT c.claim_number, c.received_date, c.airport_code, c.claim_amount,
                 c.close_amount, s.status_name, c.claim_id, c.passenger_id, c.assigned_officer
            FROM claims c JOIN claim_statuses s ON s.status_id=c.status_id
           WHERE c.assigned_officer=v_id ORDER BY c.claim_id DESC
        ) WHERE ROWNUM <= 100;
    ELSIF v_role IN ('ADMIN','MANAGER') THEN
      pkg_security.check_access(p_user_id, 'VIEW_CLAIMS');
      OPEN p_rows FOR
        SELECT * FROM (
          SELECT c.claim_number, c.received_date, c.airport_code, c.claim_amount,
                 c.close_amount, s.status_name, c.claim_id, c.passenger_id, c.assigned_officer
            FROM claims c JOIN claim_statuses s ON s.status_id=c.status_id
           ORDER BY c.claim_id DESC
        ) WHERE ROWNUM <= 100;
    ELSE
      RAISE_APPLICATION_ERROR(-20002, 'Role cannot view claims.');
    END IF;
    pkg_security.clear_context;
  EXCEPTION WHEN OTHERS THEN pkg_security.clear_context; RAISE;
  END;

  PROCEDURE dashboard_stats(p_user_id IN NUMBER, p_records OUT NUMBER,
                            p_airports OUT NUMBER, p_claims OUT NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_ANALYTICS');
    SELECT COUNT(*), COUNT(DISTINCT airport_code), NVL(SUM(claim_count),0)
      INTO p_records, p_airports, p_claims FROM monthly_claim_stats;
    pkg_security.clear_context;
  EXCEPTION WHEN OTHERS THEN pkg_security.clear_context; RAISE;
  END;

  PROCEDURE get_predictions(p_user_id IN NUMBER, p_evaluations OUT SYS_REFCURSOR,
                            p_forecasts OUT SYS_REFCURSOR, p_alerts OUT SYS_REFCURSOR) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_ANALYTICS');
    OPEN p_evaluations FOR SELECT airport_code, method, ROUND(mae,2) mae
      FROM prediction_eval ORDER BY airport_code, mae;
    OPEN p_forecasts FOR SELECT airport_code, target_month, method, predicted_count
      FROM predictions ORDER BY airport_code, method;
    OPEN p_alerts FOR SELECT alert_type, airport_code, message, severity, is_read, created_at
      FROM alerts ORDER BY created_at DESC;
    pkg_security.clear_context;
  EXCEPTION WHEN OTHERS THEN pkg_security.clear_context; RAISE;
  END;

  PROCEDURE ai_query(p_user_id IN NUMBER, p_query_type IN VARCHAR2, p_rows OUT SYS_REFCURSOR) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'ASK_AI');
    CASE p_query_type
      WHEN 'airport' THEN
        OPEN p_rows FOR SELECT airport_code, SUM(claim_count) total_claims
          FROM monthly_claim_stats
         WHERE month_start >= DATE '2015-01-01' AND month_start < DATE '2016-01-01'
         GROUP BY airport_code ORDER BY total_claims DESC FETCH FIRST 1 ROW ONLY;
      WHEN 'total' THEN
        OPEN p_rows FOR SELECT SUM(claim_count) total_claims
          FROM monthly_claim_stats
         WHERE month_start >= DATE '2015-01-01' AND month_start < DATE '2016-01-01';
      WHEN 'prediction' THEN
        OPEN p_rows FOR SELECT method, ROUND(AVG(mae),2) avg_mae
          FROM prediction_eval GROUP BY method ORDER BY avg_mae;
      ELSE RAISE_APPLICATION_ERROR(-20028, 'Unsupported assistant query.');
    END CASE;
    pkg_security.clear_context;
  EXCEPTION WHEN OTHERS THEN pkg_security.clear_context; RAISE;
  END;
END pkg_web;
/
SHOW ERRORS PACKAGE PKG_WEB
SHOW ERRORS PACKAGE BODY PKG_WEB

DECLARE v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_objects
   WHERE object_name='PKG_WEB' AND object_type IN ('PACKAGE','PACKAGE BODY') AND status='VALID';
  IF v_count <> 2 THEN RAISE_APPLICATION_ERROR(-20995, 'PKG_WEB did not compile VALID.'); END IF;
END;
/

INSERT INTO role_permissions(role_id, action_code)
SELECT r.role_id, 'VIEW_CLAIMS' FROM roles r
 WHERE r.role_name IN ('ADMIN','MANAGER','OFFICER')
   AND NOT EXISTS (SELECT 1 FROM role_permissions p WHERE p.role_id=r.role_id AND p.action_code='VIEW_CLAIMS');
COMMIT;

GRANT EXECUTE ON pkg_web TO sllpas_admin, sllpas_manager_one, sllpas_officer_gone,
  sllpas_officer_one, sllpas_officer_two, sllpas_passenger_one, sllpas_passenger_two;
GRANT EXECUTE ON pkg_claims TO sllpas_admin, sllpas_manager_one, sllpas_officer_gone,
  sllpas_officer_one, sllpas_officer_two, sllpas_passenger_one, sllpas_passenger_two;
PROMPT Test-only PKG_WEB created. No table grants or data changes were made.
