-- 04_security_rules.sql : roles, access check, rules, triggers, history

-- Roles and users (safe to run twice)
MERGE INTO app_role r
USING (SELECT 1 AS id, 'ADMIN' AS nm FROM dual UNION ALL
       SELECT 2, 'ANALYST' FROM dual UNION ALL
       SELECT 3, 'FIELD_OFFICER' FROM dual UNION ALL
       SELECT 4, 'VIEWER' FROM dual) s
ON (r.role_name = s.nm)
WHEN NOT MATCHED THEN INSERT (role_id, role_name) VALUES (s.id, s.nm);

MERGE INTO app_user u
USING (SELECT 'admin_eric' AS nm, 1 AS rid, 'ACTIVE' AS st FROM dual UNION ALL
       SELECT 'analyst_grace', 2, 'ACTIVE' FROM dual UNION ALL
       SELECT 'officer_jean', 3, 'ACTIVE' FROM dual UNION ALL
       SELECT 'viewer_aline', 4, 'ACTIVE' FROM dual UNION ALL
       SELECT 'officer_old', 3, 'INACTIVE' FROM dual) s
ON (u.username = s.nm)
WHEN NOT MATCHED THEN INSERT (username, role_id, status) VALUES (s.nm, s.rid, s.st);
COMMIT;

-- Rule limits in ONE place: change a value here to change the rule live
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_hh_size CONSTANT NUMBER := 1;
  c_max_hh_size CONSTANT NUMBER := 20;
  c_min_age     CONSTANT NUMBER := 0;
  c_max_age     CONSTANT NUMBER := 110;
END pkg_rules;
/

-- Who is the user, and what may they do?
CREATE OR REPLACE PACKAGE pkg_security AS
  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2);
  FUNCTION  get_user RETURN VARCHAR2;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_user VARCHAR2(50);

  FUNCTION get_user RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_user, SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END get_user;

  -- The permission list: one place to read who can do what
  FUNCTION role_allows(p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p_role = 'ADMIN' THEN
      RETURN TRUE;
    ELSIF p_role = 'ANALYST' THEN
      IF p_action IN ('VIEW_REPORT', 'RUN_PREDICTION') THEN RETURN TRUE; END IF;
    ELSIF p_role = 'FIELD_OFFICER' THEN
      IF p_action IN ('VIEW_REPORT', 'ADD_HOUSEHOLD', 'UPDATE_CONSUMPTION') THEN RETURN TRUE; END IF;
    ELSIF p_role = 'VIEWER' THEN
      IF p_action = 'VIEW_REPORT' THEN RETURN TRUE; END IF;
    END IF;
    RETURN FALSE;
  END role_allows;

  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2) IS
    v_status app_user.status%TYPE;
    v_role   app_role.role_name%TYPE;
  BEGIN
    SELECT u.status, r.role_name INTO v_status, v_role
    FROM app_user u JOIN app_role r ON r.role_id = u.role_id
    WHERE u.username = p_username;

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20201, 'Your account is inactive. Contact the admin.');
    END IF;
    IF NOT role_allows(v_role, p_action) THEN
      RAISE_APPLICATION_ERROR(-20202, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;
    g_user := p_username;   -- remember who is working, for the history table
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20200, 'Unknown user: ' || p_username);
  END check_access;
END pkg_security;
/

-- Business actions. Every one checks the role FIRST.
CREATE OR REPLACE PACKAGE pkg_household AS
  PROCEDURE add_household(p_user IN VARCHAR2, p_household_id IN VARCHAR2,
                          p_district_id IN NUMBER, p_area_type_id IN NUMBER, p_hh_size IN NUMBER);
  PROCEDURE update_consumption(p_user IN VARCHAR2, p_household_id IN VARCHAR2,
                               p_new_consumption IN NUMBER, p_reason IN VARCHAR2);
END pkg_household;
/

CREATE OR REPLACE PACKAGE BODY pkg_household AS
  e_parent_missing EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_parent_missing, -2291);

  PROCEDURE add_household(p_user IN VARCHAR2, p_household_id IN VARCHAR2,
                          p_district_id IN NUMBER, p_area_type_id IN NUMBER, p_hh_size IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user, 'ADD_HOUSEHOLD');
    IF p_hh_size IS NULL
       OR p_hh_size NOT BETWEEN pkg_rules.c_min_hh_size AND pkg_rules.c_max_hh_size THEN
      RAISE_APPLICATION_ERROR(-20211, 'Household size must be between ' || pkg_rules.c_min_hh_size
                              || ' and ' || pkg_rules.c_max_hh_size || ' (rule R1).');
    END IF;
    INSERT INTO household_clean (household_id, district_id, area_type_id, hh_size)
    VALUES (p_household_id, p_district_id, p_area_type_id, p_hh_size);
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (p_user, 'INSERT', 'HOUSEHOLD_CLEAN', p_household_id, 'size=' || p_hh_size);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Household ' || p_household_id || ' added by ' || p_user || '.');
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(-20212, 'Household ' || p_household_id || ' already exists (rule R2).');
    WHEN e_parent_missing THEN
      RAISE_APPLICATION_ERROR(-20213, 'Unknown district or area type (rule R3).');
  END add_household;

  PROCEDURE update_consumption(p_user IN VARCHAR2, p_household_id IN VARCHAR2,
                               p_new_consumption IN NUMBER, p_reason IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'UPDATE_CONSUMPTION');
    IF p_reason IS NULL THEN
      RAISE_APPLICATION_ERROR(-20214, 'A reason is required to change consumption (rule R4).');
    END IF;
    IF p_new_consumption IS NULL OR p_new_consumption < 0 THEN
      RAISE_APPLICATION_ERROR(-20215, 'Consumption cannot be empty or negative (rule R5).');
    END IF;
    UPDATE household_poverty_clean SET consumption = p_new_consumption
    WHERE household_id = p_household_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20216, 'Household ' || p_household_id || ' not found (rule R6).');
    END IF;
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
    VALUES (p_user, 'DECISION', 'HOUSEHOLD_POVERTY_CLEAN', p_household_id,
            SUBSTR('reason: ' || p_reason, 1, 200));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Consumption updated. Status was recalculated automatically.');
  END update_consumption;
END pkg_household;
/

-- AUTOMATIC ACTION 1: fill a calculated value (status from consumption)
CREATE OR REPLACE TRIGGER trg_poverty_status_auto
BEFORE UPDATE OF consumption ON household_poverty_clean
FOR EACH ROW
BEGIN
  :NEW.poverty_status := eicv7_classify_poverty(:NEW.consumption);
END;
/

-- AUTOMATIC ACTION 2: create an alert when a household becomes extremely poor
CREATE OR REPLACE TRIGGER trg_poverty_alert
AFTER UPDATE ON household_poverty_clean
FOR EACH ROW
WHEN (NEW.poverty_status = 'EXTREME_POOR' AND OLD.poverty_status <> 'EXTREME_POOR')
BEGIN
  INSERT INTO poverty_alert (household_id, message)
  VALUES (:NEW.household_id, 'Household moved to EXTREME_POOR (was ' || :OLD.poverty_status || ')');
END;
/

-- AUTOMATIC ACTION 3: block a household size that breaks the rule
CREATE OR REPLACE TRIGGER trg_block_bad_size
BEFORE INSERT OR UPDATE OF hh_size ON household_clean
FOR EACH ROW
BEGIN
  IF :NEW.hh_size NOT BETWEEN pkg_rules.c_min_hh_size AND pkg_rules.c_max_hh_size THEN
    RAISE_APPLICATION_ERROR(-20230, 'Household size must be between ' || pkg_rules.c_min_hh_size
                            || ' and ' || pkg_rules.c_max_hh_size || ' (rule R1).');
  END IF;
END;
/

-- AUTOMATIC ACTION 4: block an impossible age
CREATE OR REPLACE TRIGGER trg_block_bad_age
BEFORE INSERT OR UPDATE OF age ON person_clean
FOR EACH ROW
BEGIN
  IF :NEW.age IS NOT NULL
     AND :NEW.age NOT BETWEEN pkg_rules.c_min_age AND pkg_rules.c_max_age THEN
    RAISE_APPLICATION_ERROR(-20231, 'Age must be between ' || pkg_rules.c_min_age
                            || ' and ' || pkg_rules.c_max_age || ' (rule R7).');
  END IF;
END;
/

-- HISTORY: who changed what and when (the user comes from pkg_security)
CREATE OR REPLACE TRIGGER trg_poverty_audit
AFTER UPDATE ON household_poverty_clean
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.get_user, 'UPDATE', 'HOUSEHOLD_POVERTY_CLEAN', :OLD.household_id,
          'status=' || :OLD.poverty_status || ', consumption=' || :OLD.consumption,
          'status=' || :NEW.poverty_status || ', consumption=' || :NEW.consumption);
END;
/

CREATE OR REPLACE TRIGGER trg_household_audit
AFTER UPDATE ON household_clean
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.get_user, 'UPDATE', 'HOUSEHOLD_CLEAN', :OLD.household_id,
          'size=' || :OLD.hh_size || ', district=' || :OLD.district_id,
          'size=' || :NEW.hh_size || ', district=' || :NEW.district_id);
END;
/

SHOW ERRORS