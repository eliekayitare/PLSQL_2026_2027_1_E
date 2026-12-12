-- TEST ONLY. Connect as SYSTEM directly to SLLPAS_TEST in the isolated test DB.
-- This file is not safe for production and must not be run against XEPDB1.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET SERVEROUTPUT ON

DECLARE
  v_user VARCHAR2(128) := SYS_CONTEXT('USERENV','SESSION_USER');
  v_pdb VARCHAR2(128) := SYS_CONTEXT('USERENV','CON_NAME');
  v_service VARCHAR2(128) := UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME'));
BEGIN
  IF v_user <> 'SYSTEM' OR v_pdb <> 'SLLPAS_TEST' OR v_service NOT LIKE '%SLLPAS_TEST%' THEN
    RAISE_APPLICATION_ERROR(-20990,'Safety stop before prompting: expected SYSTEM in SLLPAS_TEST.');
  END IF;
END;
/

ACCEPT flask_proxy_password CHAR PROMPT 'Password for SLLPAS_FLASK if it must be created (not echoed): ' HIDE

DECLARE
  v_pdb VARCHAR2(128) := SYS_CONTEXT('USERENV','CON_NAME');
  v_service VARCHAR2(128) := UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME'));
  v_count PLS_INTEGER;
  v_password VARCHAR2(128) := '&flask_proxy_password';
  v_status VARCHAR2(32);
  v_common VARCHAR2(3);
  v_sys_privileges PLS_INTEGER;
  v_session_privilege PLS_INTEGER;
  v_roles PLS_INTEGER;
  v_object_grants PLS_INTEGER;
BEGIN
  IF v_pdb <> 'SLLPAS_TEST' OR v_service NOT LIKE '%SLLPAS_TEST%' THEN
    RAISE_APPLICATION_ERROR(-20991, 'TEST SAFETY STOP: expected SLLPAS_TEST, found ' || v_pdb);
  END IF;
  SELECT COUNT(*) INTO v_count FROM all_users WHERE username='SLLPAS';
  IF v_count <> 1 THEN
    RAISE_APPLICATION_ERROR(-20992, 'Expected the restored SLLPAS schema in SLLPAS_TEST.');
  END IF;
  SELECT COUNT(*) INTO v_count FROM all_users WHERE username IN
    ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE','SLLPAS_OFFICER_ONE',
     'SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO');
  IF v_count <> 7 THEN
    RAISE_APPLICATION_ERROR(-20993, 'Provision all seven application logins before proxy setup.');
  END IF;
  SELECT COUNT(*) INTO v_count FROM dba_users WHERE username IN
    ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE','SLLPAS_OFFICER_ONE',
     'SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO') AND common='NO';
  IF v_count <> 7 THEN
    RAISE_APPLICATION_ERROR(-20994, 'Safety stop: each application login must be local to SLLPAS_TEST.');
  END IF;
  IF NOT REGEXP_LIKE(v_password, '^[A-Za-z0-9#$_.-]{16,30}$') THEN
    RAISE_APPLICATION_ERROR(-20994, 'Use a 16-30 character password from letters, digits, # $ _ . -');
  END IF;
  SELECT COUNT(*) INTO v_count FROM all_users WHERE username='SLLPAS_FLASK';
  IF v_count=0 THEN
    EXECUTE IMMEDIATE 'CREATE USER SLLPAS_FLASK IDENTIFIED BY "' || v_password || '" ACCOUNT UNLOCK';
    EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO SLLPAS_FLASK';
  ELSE
    SELECT account_status, common INTO v_status, v_common
      FROM dba_users WHERE username='SLLPAS_FLASK';
    IF v_status <> 'OPEN' OR v_common <> 'NO' THEN
      RAISE_APPLICATION_ERROR(-20995,
        'SLLPAS_FLASK is not an OPEN PDB-local account; preserving it and stopping.');
    END IF;
    SELECT COUNT(*) INTO v_sys_privileges FROM dba_sys_privs WHERE grantee='SLLPAS_FLASK';
    SELECT COUNT(*) INTO v_session_privilege FROM dba_sys_privs
     WHERE grantee='SLLPAS_FLASK' AND privilege='CREATE SESSION';
    SELECT COUNT(*) INTO v_roles FROM dba_role_privs WHERE grantee='SLLPAS_FLASK';
    SELECT COUNT(*) INTO v_object_grants FROM dba_tab_privs WHERE grantee='SLLPAS_FLASK';
    IF v_sys_privileges <> 1 OR v_session_privilege <> 1 OR v_roles <> 0 OR v_object_grants <> 0 THEN
      RAISE_APPLICATION_ERROR(-20996,
        'SLLPAS_FLASK has unexpected grants; preserving it and stopping.');
    END IF;
  END IF;
END;
/

DECLARE
  v_count PLS_INTEGER;
  v_auth_required PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_auth_required FROM dba_proxies
   WHERE proxy='SLLPAS_FLASK' AND authentication='YES'
     AND client IN ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE',
                    'SLLPAS_OFFICER_ONE','SLLPAS_OFFICER_TWO',
                    'SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO');
  IF v_auth_required <> 0 THEN
    RAISE_APPLICATION_ERROR(-20996,
      'Existing proxy mappings require client passwords; preserving them and stopping.');
  END IF;
  FOR u IN (SELECT username FROM all_users WHERE username IN
    ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE','SLLPAS_OFFICER_ONE',
     'SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO')) LOOP
    SELECT COUNT(*) INTO v_count FROM dba_proxies
     WHERE proxy='SLLPAS_FLASK' AND client=u.username;
    IF v_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER USER '||u.username||' GRANT CONNECT THROUGH SLLPAS_FLASK';
    END IF;
  END LOOP;
END;
/

DECLARE
  v_user VARCHAR2(128);
  v_pdb VARCHAR2(128);
  v_service VARCHAR2(128);
  v_status VARCHAR2(32);
  v_common VARCHAR2(3);
  v_privileges PLS_INTEGER;
  v_session_privilege PLS_INTEGER;
  v_roles PLS_INTEGER;
  v_table_grants PLS_INTEGER;
  v_proxy_links PLS_INTEGER;
BEGIN
  v_user := SYS_CONTEXT('USERENV','SESSION_USER');
  v_pdb := SYS_CONTEXT('USERENV','CON_NAME');
  v_service := UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME'));
  IF v_user <> 'SYSTEM' OR v_pdb <> 'SLLPAS_TEST' OR v_service NOT LIKE '%SLLPAS_TEST%' THEN
    RAISE_APPLICATION_ERROR(-20997,'Safety stop during verification: expected SYSTEM in SLLPAS_TEST.');
  END IF;

  SELECT account_status, common INTO v_status, v_common
    FROM dba_users WHERE username='SLLPAS_FLASK';
  SELECT COUNT(*) INTO v_privileges FROM dba_sys_privs WHERE grantee='SLLPAS_FLASK';
  SELECT COUNT(*) INTO v_session_privilege FROM dba_sys_privs
   WHERE grantee='SLLPAS_FLASK' AND privilege='CREATE SESSION';
  SELECT COUNT(*) INTO v_roles FROM dba_role_privs WHERE grantee='SLLPAS_FLASK';
  SELECT COUNT(*) INTO v_table_grants FROM dba_tab_privs WHERE grantee='SLLPAS_FLASK';
  SELECT COUNT(*) INTO v_proxy_links FROM dba_proxies
   WHERE proxy='SLLPAS_FLASK' AND authentication='NO' AND client IN
    ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE','SLLPAS_OFFICER_ONE',
     'SLLPAS_OFFICER_TWO','SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO');

  IF v_status <> 'OPEN' OR v_common <> 'NO' OR v_privileges <> 1
     OR v_session_privilege <> 1 OR v_roles <> 0 OR v_table_grants <> 0 THEN
    RAISE_APPLICATION_ERROR(-20998,
      'Proxy account verification failed: expected OPEN, only CREATE SESSION, no roles or SLLPAS table grants.');
  END IF;
  IF v_proxy_links <> 7 THEN
    RAISE_APPLICATION_ERROR(-20999,'Expected seven CONNECT THROUGH mappings; found '||v_proxy_links);
  END IF;
  DBMS_OUTPUT.PUT_LINE('PASS | SLLPAS_FLASK is OPEN with only CREATE SESSION; no roles or SLLPAS object grants.');
  DBMS_OUTPUT.PUT_LINE('PASS | Seven application accounts have CONNECT THROUGH SLLPAS_FLASK.');
END;
/

SELECT proxy, client
  FROM dba_proxies
 WHERE proxy='SLLPAS_FLASK'
   AND client IN ('SLLPAS_ADMIN','SLLPAS_MANAGER_ONE','SLLPAS_OFFICER_GONE',
                  'SLLPAS_OFFICER_ONE','SLLPAS_OFFICER_TWO',
                  'SLLPAS_PASSENGER_ONE','SLLPAS_PASSENGER_TWO')
 ORDER BY client;
PROMPT Test-only proxy account setup completed. No table privileges were granted.
UNDEFINE flask_proxy_password
