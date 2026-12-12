-- TEST ONLY. Run as SLLPAS connected to the isolated SLLPAS_TEST service.
-- Installs the prepared security/claim packages and triggers, followed by the
-- narrow PKG_WEB API. Does not execute data loads, claims procedures, demos,
-- analytics refreshes, forecasts, reset scripts, or staging scripts.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
  v_service VARCHAR2(128) := UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME'));
  v_claims NUMBER;
  v_accounts NUMBER;
BEGIN
  IF SYS_CONTEXT('USERENV','CON_NAME') <> 'SLLPAS_TEST'
     OR SYS_CONTEXT('USERENV','SESSION_USER') <> 'SLLPAS'
     OR v_service NOT LIKE '%SLLPAS_TEST%' THEN
    RAISE_APPLICATION_ERROR(-20991, 'TEST SAFETY STOP: connect as SLLPAS to SLLPAS_TEST service.');
  END IF;
  SELECT COUNT(*) INTO v_claims FROM claims;
  IF v_claims <> 190743 THEN
    RAISE_APPLICATION_ERROR(-20997, 'TEST SAFETY STOP: expected 190743 restored claims; found ' || v_claims);
  END IF;
  SELECT COUNT(*) INTO v_accounts FROM all_users WHERE username IN
    ('SLLPAS_FLASK','SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE',
     'SLLPAS_OFFICER_ONE','SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO');
  IF v_accounts <> 8 THEN
    RAISE_APPLICATION_ERROR(-20993, 'TEST SAFETY STOP: provision seven app accounts and SLLPAS_FLASK first.');
  END IF;
END;
/

@@03_security_rules.sql
@@05_claims_pkg.sql
@@06_triggers.sql
@@test_flask_package.sql

DECLARE
  v_claims NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_claims FROM claims;
  IF v_claims <> 190743 THEN
    RAISE_APPLICATION_ERROR(-20998, 'Unexpected claim count after test security installation.');
  END IF;
END;
/
PROMPT Test-only security installation completed; the claim count remains 190743.
