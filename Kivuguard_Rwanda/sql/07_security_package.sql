SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE pkg_security AUTHID DEFINER AS
  PROCEDURE login(p_username VARCHAR2, p_password VARCHAR2);
  PROCEDURE logout;
  FUNCTION get_current_user_id RETURN NUMBER;
  FUNCTION get_current_role RETURN VARCHAR2;
  PROCEDURE require_login;
  PROCEDURE require_role(p_role VARCHAR2);
  PROCEDURE require_district(p_district_id NUMBER);
  PROCEDURE create_user(p_username VARCHAR2, p_password VARCHAR2,
    p_full_name VARCHAR2, p_role VARCHAR2, p_district_id NUMBER DEFAULT NULL);
  PROCEDURE change_password(p_old_password VARCHAR2, p_new_password VARCHAR2);
END pkg_security;
/
CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_user_id NUMBER;
  c_iterations CONSTANT PLS_INTEGER := 600000;
  FUNCTION derive_key(p_password VARCHAR2, p_salt RAW) RETURN RAW IS
    v_key RAW(32767) := UTL_I18N.STRING_TO_RAW(p_password,'AL32UTF8');
    v_u RAW(32);
    v_result RAW(32);
  BEGIN
    v_u := DBMS_CRYPTO.MAC(UTL_RAW.CONCAT(p_salt, HEXTORAW('00000001')), DBMS_CRYPTO.HMAC_SH256, v_key);
    v_result := v_u;
    FOR i IN 2..c_iterations LOOP
      v_u := DBMS_CRYPTO.MAC(v_u, DBMS_CRYPTO.HMAC_SH256, v_key);
      v_result := UTL_RAW.BIT_XOR(v_result,v_u);
    END LOOP;
    RETURN v_result;
  END;
  FUNCTION make_hash(p_password VARCHAR2) RETURN VARCHAR2 IS
    v_salt RAW(16);
  BEGIN
    IF p_password IS NULL OR LENGTH(p_password) < 12 OR LENGTHB(p_password)>256 THEN
      RAISE_APPLICATION_ERROR(-20201,'Password must have at least 12 characters and at most 256 bytes');
    END IF;
    v_salt := DBMS_CRYPTO.RANDOMBYTES(16);
    RETURN 'PBKDF2$600000$'||RAWTOHEX(v_salt)||'$'||RAWTOHEX(derive_key(p_password,v_salt));
  END;
  FUNCTION matches(p_password VARCHAR2,p_hash VARCHAR2) RETURN BOOLEAN IS
    v_expected RAW(32);
    v_actual RAW(32);
  BEGIN
    IF p_password IS NULL OR LENGTHB(p_password)>256 OR NOT REGEXP_LIKE(p_hash,'^PBKDF2\$600000\$[0-9A-F]{32}\$[0-9A-F]{64}$','c') THEN RETURN FALSE; END IF;
    v_expected := HEXTORAW(REGEXP_SUBSTR(p_hash,'[^$]+',1,4));
    v_actual := derive_key(p_password,HEXTORAW(REGEXP_SUBSTR(p_hash,'[^$]+',1,3)));
    RETURN UTL_RAW.COMPARE(UTL_RAW.BIT_XOR(v_expected,v_actual),HEXTORAW(RPAD('0',64,'0')))=0;
  END;
  PROCEDURE audit_event(p_action VARCHAR2,p_id NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO audit_logs(user_id,database_user,table_name,record_id,action_type)
    VALUES(p_id,SYS_CONTEXT('USERENV','SESSION_USER'),'USERS',p_id,p_action);
    COMMIT;
  EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
  END;
  FUNCTION get_current_user_id RETURN NUMBER IS
    v_count NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_count FROM users WHERE user_id=g_user_id AND status='ACTIVE';
    IF v_count=1 THEN RETURN g_user_id; END IF;
    RETURN NULL;
  END;
  FUNCTION get_current_role RETURN VARCHAR2 IS
  BEGIN
    RETURN fn_get_user_role(get_current_user_id());
  END;
  PROCEDURE require_login IS
  BEGIN
    IF get_current_user_id() IS NULL THEN
      audit_event('DENIED',NULL);
      RAISE_APPLICATION_ERROR(-20202,'Authentication required');
    END IF;
  END;
  PROCEDURE require_role(p_role VARCHAR2) IS
    v_role VARCHAR2(50);
  BEGIN
    require_login;
    v_role := get_current_role();
    IF p_role IS NULL OR v_role IS NULL OR v_role<>p_role THEN
      audit_event('DENIED',g_user_id);
      RAISE_APPLICATION_ERROR(-20203,'Role permission denied');
    END IF;
  END;
  PROCEDURE require_district(p_district_id NUMBER) IS
    v_district NUMBER;
    v_role VARCHAR2(50);
BEGIN
    require_login;

    v_role := get_current_role();

    IF v_role IS NULL
       OR v_role NOT IN ('OFFICER', 'FISHERMAN') THEN
        audit_event('DENIED', g_user_id);
        RAISE_APPLICATION_ERROR(
            -20203, 'Role permission denied'
        );
    END IF;

    SELECT district_id INTO v_district
    FROM users
    WHERE user_id = g_user_id;

    IF v_district IS NULL
       OR p_district_id IS NULL
       OR v_district <> p_district_id THEN
        audit_event('DENIED', g_user_id);
        RAISE_APPLICATION_ERROR(
            -20204, 'District permission denied'
        );
    END IF;
END require_district;
  PROCEDURE login(p_username VARCHAR2,p_password VARCHAR2) IS
    v_id NUMBER; v_hash VARCHAR2(255); v_status VARCHAR2(15);
  BEGIN
    g_user_id := NULL;
    BEGIN
      SELECT user_id,password_hash,status INTO v_id,v_hash,v_status FROM users WHERE username=LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      audit_event('DENIED',NULL);
      RAISE_APPLICATION_ERROR(-20205,'Invalid credentials or inactive account');
    END;
    IF v_status<>'ACTIVE' OR NOT matches(p_password,v_hash) THEN
      audit_event('DENIED',v_id);
      RAISE_APPLICATION_ERROR(-20205,'Invalid credentials or inactive account');
    END IF;
    audit_event('LOGIN',v_id);
    g_user_id := v_id;
  END;
  PROCEDURE logout IS
    v_id NUMBER := get_current_user_id();
  BEGIN
    g_user_id := NULL;
    IF v_id IS NOT NULL THEN audit_event('LOGOUT',v_id); END IF;
  END;
  PROCEDURE create_user(p_username VARCHAR2,p_password VARCHAR2,p_full_name VARCHAR2,p_role VARCHAR2,p_district_id NUMBER DEFAULT NULL) IS
    v_role NUMBER; v_count NUMBER; v_hash VARCHAR2(255);
  BEGIN
    -- Bootstrap only by schema owner, only while USERS is empty.
    IF SYS_CONTEXT('USERENV','SESSION_USER')='KIVUGUARD' AND g_user_id IS NULL THEN
      LOCK TABLE users IN EXCLUSIVE MODE;
      SELECT COUNT(*) INTO v_count FROM users;
      IF v_count<>0 OR p_role IS NULL OR p_role<>'ADMIN' THEN require_role('ADMIN'); END IF;
    ELSE require_role('ADMIN'); END IF;
    IF p_role IS NULL OR p_role NOT IN ('ADMIN','OFFICER','FISHERMAN') OR (p_role IN ('OFFICER','FISHERMAN') AND p_district_id IS NULL) THEN
      RAISE_APPLICATION_ERROR(-20206,'Invalid role or missing district');
    END IF;
    SELECT role_id INTO v_role FROM roles WHERE role_name=p_role;
    v_hash := make_hash(p_password);
    INSERT INTO users(role_id,district_id,full_name,username,password_hash,status)
    VALUES(v_role,p_district_id,p_full_name,LOWER(TRIM(p_username)),v_hash,'ACTIVE');
  END;
  PROCEDURE change_password(p_old_password VARCHAR2,p_new_password VARCHAR2) IS
    v_hash VARCHAR2(255); v_new VARCHAR2(255);
  BEGIN
    require_login;
    SELECT password_hash INTO v_hash FROM users WHERE user_id=g_user_id FOR UPDATE;
    IF NOT matches(p_old_password,v_hash) THEN RAISE_APPLICATION_ERROR(-20205,'Invalid credentials'); END IF;
    v_new := make_hash(p_new_password);
    UPDATE users SET password_hash=v_new WHERE user_id=g_user_id;
    g_user_id := NULL;
  END;
END pkg_security;
/
SHOW ERRORS PACKAGE pkg_security;
SHOW ERRORS PACKAGE BODY pkg_security;
SELECT object_name,object_type,status FROM user_objects WHERE object_name='PKG_SECURITY';
