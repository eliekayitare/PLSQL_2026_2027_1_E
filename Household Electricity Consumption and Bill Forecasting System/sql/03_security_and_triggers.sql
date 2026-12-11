-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 03_security_and_triggers.sql
-- Purpose  : Security context package (custom exceptions, role & ACTIVE user
--            enforcement) + 5 event-driven triggers.
--
-- ENFORCED PL/SQL RULES:
--   ORA-20001 : Inactive/Suspended block  -> PKG_SECURITY_CTX + TRG (all DML)
--   ORA-20002 : Role permission checks    -> PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE
--   ORA-20003 : Sensor bounds validation  -> TRG_CONSUMPTION_VALIDATE_GUARD
--   ORA-20004 : Duplicate timestamp block -> TRG_CONSUMPTION_VALIDATE_GUARD
--   Trigger 2 : 80% monthly budget alert  -> TRG_CONSUMPTION_BUDGET_ALERT
--   Trigger 3 : Audit TARIFF_TIERS        -> TRG_AUDIT_TARIFF_TIERS
--   Trigger 4 : Audit USERS status/role   -> TRG_AUDIT_USERS_STATUS
--   Trigger 5 : Audit CONSUMPTION_LOGS    -> TRG_AUDIT_CONSUMPTION_CHANGES
-- =============================================================================

CREATE OR REPLACE PACKAGE PKG_SECURITY_CTX AS
    -- -------------------------------------------------------------------------
    -- Custom Business Exceptions
    -- -------------------------------------------------------------------------
    e_inactive_account      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_account, -20001);   -- ORA-20001

    e_unauthorized_role     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unauthorized_role, -20002);  -- ORA-20002

    e_sensor_bounds         EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_sensor_bounds, -20003);      -- ORA-20003

    e_duplicate_timestamp   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_duplicate_timestamp, -20004);-- ORA-20004

    e_invalid_config        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_config, -20005);

    e_not_found_forbidden   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_not_found_forbidden, -20006);

    e_inactive_meter        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_meter, -20007);

    -- Session state for auditing & context-aware triggers
    g_current_user_id   NUMBER;
    g_current_username  VARCHAR2(60);
    g_current_role      VARCHAR2(30);

    -- Validates user exists and is ACTIVE; sets session context
    PROCEDURE SET_ACTOR(p_username IN VARCHAR2);

    FUNCTION GET_ACTOR_ID       RETURN NUMBER;
    FUNCTION GET_ACTOR_USERNAME RETURN VARCHAR2;

    -- Enforces ACTIVE status and allowed roles; raises -20001 or -20002
    PROCEDURE REQUIRE_ACTIVE_ROLE(
        p_username      IN  VARCHAR2,
        p_allowed_roles IN  VARCHAR2,
        p_user_id       OUT NUMBER,
        p_role_name     OUT VARCHAR2
    );
END PKG_SECURITY_CTX;
/

CREATE OR REPLACE PACKAGE BODY PKG_SECURITY_CTX AS

    -- -------------------------------------------------------------------------
    -- SET_ACTOR: Loads session context; raises ORA-20001 if not ACTIVE
    -- -------------------------------------------------------------------------
    PROCEDURE SET_ACTOR(p_username IN VARCHAR2) IS
        v_uid    USERS.user_id%TYPE;
        v_role   USERS.role_name%TYPE;
        v_status USERS.account_status%TYPE;
    BEGIN
        SELECT user_id, role_name, account_status
          INTO v_uid, v_role, v_status
          FROM USERS
         WHERE LOWER(username) = LOWER(TRIM(p_username));

        -- ORA-20001: Inactive/Suspended block
        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'ACCESS DENIED [ORA-20001]: Account "' || p_username || '" is ' || v_status ||
                '. Inactive or suspended users are blocked from all database actions.'
            );
        END IF;

        g_current_user_id  := v_uid;
        g_current_username := LOWER(TRIM(p_username));
        g_current_role     := v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'USER NOT FOUND [ORA-20006]: Unknown system username "' || p_username || '".'
            );
    END SET_ACTOR;

    FUNCTION GET_ACTOR_ID RETURN NUMBER IS
    BEGIN
        RETURN g_current_user_id;
    END GET_ACTOR_ID;

    FUNCTION GET_ACTOR_USERNAME RETURN VARCHAR2 IS
    BEGIN
        RETURN NVL(g_current_username, USER);
    END GET_ACTOR_USERNAME;

    -- -------------------------------------------------------------------------
    -- REQUIRE_ACTIVE_ROLE:
    --   Raises ORA-20001 if account is not ACTIVE
    --   Raises ORA-20002 if role is not in p_allowed_roles
    -- -------------------------------------------------------------------------
    PROCEDURE REQUIRE_ACTIVE_ROLE(
        p_username      IN  VARCHAR2,
        p_allowed_roles IN  VARCHAR2,
        p_user_id       OUT NUMBER,
        p_role_name     OUT VARCHAR2
    ) IS
        v_status USERS.account_status%TYPE;
    BEGIN
        SELECT user_id, role_name, account_status
          INTO p_user_id, p_role_name, v_status
          FROM USERS
         WHERE LOWER(username) = LOWER(TRIM(p_username));

        -- ORA-20001: Inactive/Suspended block
        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'ACCESS DENIED [ORA-20001]: Account "' || p_username || '" has status ' || v_status ||
                '. Only ACTIVE accounts may execute system operations.'
            );
        END IF;

        -- ORA-20002: Role permission check
        IF INSTR(',' || UPPER(p_allowed_roles) || ',', ',' || UPPER(p_role_name) || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'UNAUTHORIZED ROLE [ORA-20002]: User "' || p_username || '" (role ' || p_role_name ||
                ') is not permitted to perform this action. Required role(s): ' || p_allowed_roles || '.'
            );
        END IF;

        g_current_user_id  := p_user_id;
        g_current_username := LOWER(TRIM(p_username));
        g_current_role     := p_role_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'USER NOT FOUND [ORA-20006]: Unknown system username "' || p_username || '".'
            );
    END REQUIRE_ACTIVE_ROLE;

END PKG_SECURITY_CTX;
/

-- =============================================================================
-- TRIGGER 1: Sensor Bounds (ORA-20003), Duplicate Timestamp (ORA-20004),
--            Meter Status & Ownership Guard
-- Enforces rules at the database level — even on direct SQL INSERT/UPDATE
-- that bypasses the application package.
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_CONSUMPTION_VALIDATE_GUARD
BEFORE INSERT OR UPDATE ON CONSUMPTION_LOGS
FOR EACH ROW
DECLARE
    v_max_kwh     SMART_METERS.max_hourly_kwh%TYPE;
    v_meter_stat  SMART_METERS.meter_status%TYPE;
    v_meter_hh_id SMART_METERS.household_id%TYPE;
    v_dup_cnt     NUMBER;
BEGIN
    -- -------------------------------------------------------------------------
    -- ORA-20003: Sensor bounds validation — NULL or negative kWh rejected
    -- -------------------------------------------------------------------------
    IF :NEW.kwh_consumed IS NULL OR :NEW.kwh_consumed < 0 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'SENSOR BOUNDS VIOLATION [ORA-20003]: Electricity consumption (kWh) cannot be NULL ' ||
            'or negative (received: ' || NVL(TO_CHAR(:NEW.kwh_consumed), 'NULL') || ').'
        );
    END IF;

    SELECT max_hourly_kwh, meter_status, household_id
      INTO v_max_kwh, v_meter_stat, v_meter_hh_id
      FROM SMART_METERS
     WHERE meter_id = :NEW.meter_id;

    -- ORA-20007: Inactive meter block
    IF v_meter_stat <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(
            -20007,
            'INACTIVE METER [ORA-20007]: Smart meter ID ' || :NEW.meter_id ||
            ' has status "' || v_meter_stat || '" and cannot accept new readings.'
        );
    END IF;

    -- ORA-20006: Ownership mismatch
    IF v_meter_hh_id <> :NEW.household_id THEN
        RAISE_APPLICATION_ERROR(
            -20006,
            'OWNERSHIP MISMATCH [ORA-20006]: Meter ID ' || :NEW.meter_id ||
            ' does not belong to household ID ' || :NEW.household_id || '.'
        );
    END IF;

    -- -------------------------------------------------------------------------
    -- ORA-20003: Sensor bounds validation — reading exceeds meter ceiling
    -- -------------------------------------------------------------------------
    IF :NEW.kwh_consumed > v_max_kwh THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'SENSOR BOUNDS VIOLATION [ORA-20003]: Hourly reading ' ||
            TO_CHAR(:NEW.kwh_consumed, 'FM99990.000') ||
            ' kWh exceeds safe smart-meter ceiling (' ||
            TO_CHAR(v_max_kwh, 'FM99990.000') || ' kWh).'
        );
    END IF;

    -- -------------------------------------------------------------------------
    -- ORA-20004: Duplicate timestamp block — one reading per meter per hour
    -- Checked here at trigger level to catch direct SQL inserts as well.
    -- -------------------------------------------------------------------------
    IF INSERTING THEN
        SELECT COUNT(*)
          INTO v_dup_cnt
          FROM CONSUMPTION_LOGS
         WHERE meter_id          = :NEW.meter_id
           AND reading_timestamp = :NEW.reading_timestamp;

        IF v_dup_cnt > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'DUPLICATE TIMESTAMP [ORA-20004]: Meter ID ' || :NEW.meter_id ||
                ' already has a reading for ' ||
                TO_CHAR(:NEW.reading_timestamp, 'YYYY-MM-DD HH24:MI:SS') || '.'
            );
        END IF;
    END IF;

    -- Keep derived temporal fields consistent with reading_timestamp
    :NEW.reading_hour  := EXTRACT(HOUR  FROM :NEW.reading_timestamp);
    :NEW.reading_month := EXTRACT(MONTH FROM :NEW.reading_timestamp);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(
            -20006,
            'METER NOT FOUND [ORA-20006]: Smart meter ID ' || :NEW.meter_id || ' does not exist.'
        );
END;
/

-- =============================================================================
-- TRIGGER 2: Automated 80% Monthly Budget Alert & Derived Totals Updater
-- Fires AFTER INSERT/UPDATE on CONSUMPTION_LOGS.
-- Updates cumulative monthly kWh & estimated RWF bill in HOUSEHOLD_BUDGETS.
-- Inserts a BUDGET_ALERTS row at >= 80% (once) and >= 100% (once).
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_CONSUMPTION_BUDGET_ALERT
AFTER INSERT OR UPDATE OF kwh_consumed ON CONSUMPTION_LOGS
FOR EACH ROW
DECLARE
    v_year          NUMBER(4);
    v_month         NUMBER(2);
    v_delta_kwh     NUMBER(12,4);
    v_budget_id     HOUSEHOLD_BUDGETS.budget_id%TYPE;
    v_kwh_limit     HOUSEHOLD_BUDGETS.budget_kwh_limit%TYPE;
    v_thresh_pct    HOUSEHOLD_BUDGETS.alert_threshold_pct%TYPE;
    v_new_cum_kwh   HOUSEHOLD_BUDGETS.cumulative_kwh%TYPE;
    v_est_rwf       NUMBER(14,2);
    v_actual_pct    NUMBER(8,2);
    v_scheme        SMART_METERS.tariff_scheme%TYPE;
    v_r1            NUMBER(10,2) := 89;
    v_r2            NUMBER(10,2) := 212;
    v_r3            NUMBER(10,2) := 249;
    v_existing_cnt  NUMBER;
BEGIN
    v_year      := EXTRACT(YEAR  FROM :NEW.reading_timestamp);
    v_month     := EXTRACT(MONTH FROM :NEW.reading_timestamp);
    v_delta_kwh := :NEW.kwh_consumed - NVL(:OLD.kwh_consumed, 0);

    BEGIN
        SELECT budget_id, budget_kwh_limit, alert_threshold_pct, cumulative_kwh
          INTO v_budget_id, v_kwh_limit, v_thresh_pct, v_new_cum_kwh
          FROM HOUSEHOLD_BUDGETS
         WHERE household_id  = :NEW.household_id
           AND billing_year  = v_year
           AND billing_month = v_month
           FOR UPDATE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- No monthly budget configured yet for this period
    END;

    v_new_cum_kwh := GREATEST(0, v_new_cum_kwh + v_delta_kwh);

    -- Look up tariff rates for the meter's scheme
    SELECT tariff_scheme INTO v_scheme
      FROM SMART_METERS
     WHERE meter_id = :NEW.meter_id;

    FOR t IN (
        SELECT tier_number, rate_per_kwh_rwf
          FROM TARIFF_TIERS
         WHERE tariff_scheme = v_scheme AND is_active = 1
    ) LOOP
        IF    t.tier_number = 1 THEN v_r1 := t.rate_per_kwh_rwf;
        ELSIF t.tier_number = 2 THEN v_r2 := t.rate_per_kwh_rwf;
        ELSIF t.tier_number = 3 THEN v_r3 := t.rate_per_kwh_rwf;
        END IF;
    END LOOP;

    -- Progressive 3-tier bill estimate (0-15, 15-50, >50 kWh)
    v_est_rwf := ROUND(
        LEAST(v_new_cum_kwh, 15) * v_r1 +
        LEAST(GREATEST(v_new_cum_kwh - 15, 0), 35) * v_r2 +
        GREATEST(v_new_cum_kwh - 50, 0) * v_r3,
        2
    );

    v_actual_pct := ROUND((v_new_cum_kwh / v_kwh_limit) * 100, 2);

    UPDATE HOUSEHOLD_BUDGETS
       SET cumulative_kwh       = v_new_cum_kwh,
           estimated_amount_rwf = v_est_rwf,
           alert_triggered_yn   = CASE WHEN v_actual_pct >= v_thresh_pct THEN 'Y'
                                        ELSE alert_triggered_yn END,
           updated_at           = SYSTIMESTAMP
     WHERE budget_id = v_budget_id;

    -- -------------------------------------------------------------------------
    -- 80% threshold alert (inserted once per billing month)
    -- -------------------------------------------------------------------------
    IF v_actual_pct >= v_thresh_pct AND v_actual_pct < 100 THEN
        SELECT COUNT(*) INTO v_existing_cnt
          FROM BUDGET_ALERTS
         WHERE household_id  = :NEW.household_id
           AND billing_year  = v_year
           AND billing_month = v_month
           AND alert_type    = 'BUDGET_THRESHOLD_80';

        IF v_existing_cnt = 0 THEN
            INSERT INTO BUDGET_ALERTS (
                household_id, budget_id, billing_year, billing_month,
                alert_type, threshold_pct, actual_pct,
                current_kwh, budget_kwh_limit, alert_message
            ) VALUES (
                :NEW.household_id, v_budget_id, v_year, v_month,
                'BUDGET_THRESHOLD_80', v_thresh_pct, v_actual_pct,
                v_new_cum_kwh, v_kwh_limit,
                'WARNING: Cumulative usage (' ||
                TO_CHAR(v_new_cum_kwh, 'FM99990.00') || ' kWh) reached ' ||
                TO_CHAR(v_actual_pct, 'FM990.0') || '% of monthly budget (' ||
                TO_CHAR(v_kwh_limit, 'FM99990.00') || ' kWh).'
            );
        END IF;

    -- -------------------------------------------------------------------------
    -- 100% exceeded alert (inserted once per billing month)
    -- -------------------------------------------------------------------------
    ELSIF v_actual_pct >= 100 THEN
        SELECT COUNT(*) INTO v_existing_cnt
          FROM BUDGET_ALERTS
         WHERE household_id  = :NEW.household_id
           AND billing_year  = v_year
           AND billing_month = v_month
           AND alert_type    = 'BUDGET_EXCEEDED_100';

        IF v_existing_cnt = 0 THEN
            INSERT INTO BUDGET_ALERTS (
                household_id, budget_id, billing_year, billing_month,
                alert_type, threshold_pct, actual_pct,
                current_kwh, budget_kwh_limit, alert_message
            ) VALUES (
                :NEW.household_id, v_budget_id, v_year, v_month,
                'BUDGET_EXCEEDED_100', 100, v_actual_pct,
                v_new_cum_kwh, v_kwh_limit,
                'CRITICAL: Monthly electricity budget EXCEEDED (' ||
                TO_CHAR(v_new_cum_kwh, 'FM99990.00') || ' kWh / ' ||
                TO_CHAR(v_kwh_limit, 'FM99990.00') || ' kWh, ' ||
                TO_CHAR(v_actual_pct, 'FM990.0') || '%).'
            );
        END IF;
    END IF;
END;
/

-- =============================================================================
-- TRIGGER 3: Mandatory Audit History for TARIFF_TIERS
-- Logs every INSERT, UPDATE (rate or active flag), and DELETE.
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_TARIFF_TIERS
AFTER INSERT OR UPDATE OR DELETE ON TARIFF_TIERS
FOR EACH ROW
DECLARE
    v_actor_id   NUMBER       := PKG_SECURITY_CTX.GET_ACTOR_ID;
    v_actor_name VARCHAR2(60) := PKG_SECURITY_CTX.GET_ACTOR_USERNAME;
BEGIN
    IF INSERTING THEN
        INSERT INTO AUDIT_HISTORY (
            table_name, record_pk, action_type, column_name,
            old_value, new_value, changed_by_user_id, changed_by_username, change_reason
        ) VALUES (
            'TARIFF_TIERS', TO_CHAR(:NEW.tier_id), 'INSERT', 'rate_per_kwh_rwf',
            NULL,
            :NEW.tariff_scheme || ' T' || :NEW.tier_number || ': ' ||
            TO_CHAR(:NEW.rate_per_kwh_rwf) || ' RWF',
            NVL(:NEW.updated_by_user_id, v_actor_id), v_actor_name,
            'Tariff tier created'
        );

    ELSIF UPDATING THEN
        IF NVL(:OLD.rate_per_kwh_rwf, -1) <> NVL(:NEW.rate_per_kwh_rwf, -1) THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'TARIFF_TIERS', TO_CHAR(:NEW.tier_id), 'UPDATE', 'rate_per_kwh_rwf',
                TO_CHAR(:OLD.rate_per_kwh_rwf), TO_CHAR(:NEW.rate_per_kwh_rwf),
                NVL(:NEW.updated_by_user_id, v_actor_id), v_actor_name,
                'Tariff rate updated for ' || :NEW.tariff_scheme || ' Tier ' || :NEW.tier_number
            );
        END IF;

        IF NVL(:OLD.is_active, -1) <> NVL(:NEW.is_active, -1) THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'TARIFF_TIERS', TO_CHAR(:NEW.tier_id), 'UPDATE', 'is_active',
                TO_CHAR(:OLD.is_active), TO_CHAR(:NEW.is_active),
                NVL(:NEW.updated_by_user_id, v_actor_id), v_actor_name,
                'Tariff active status changed'
            );
        END IF;

    ELSIF DELETING THEN
        INSERT INTO AUDIT_HISTORY (
            table_name, record_pk, action_type, column_name,
            old_value, new_value, changed_by_user_id, changed_by_username, change_reason
        ) VALUES (
            'TARIFF_TIERS', TO_CHAR(:OLD.tier_id), 'DELETE', 'rate_per_kwh_rwf',
            TO_CHAR(:OLD.rate_per_kwh_rwf), NULL,
            v_actor_id, v_actor_name,
            'Tariff tier deleted'
        );
    END IF;
END;
/

-- =============================================================================
-- TRIGGER 4: Mandatory Audit History for USERS (Status & Role Changes)
-- Logs account provisioning, status changes, and role reassignments.
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_USERS_STATUS
AFTER INSERT OR UPDATE OF account_status, role_name ON USERS
FOR EACH ROW
DECLARE
    v_actor_id   NUMBER       := PKG_SECURITY_CTX.GET_ACTOR_ID;
    v_actor_name VARCHAR2(60) := PKG_SECURITY_CTX.GET_ACTOR_USERNAME;
BEGIN
    IF INSERTING THEN
        INSERT INTO AUDIT_HISTORY (
            table_name, record_pk, action_type, column_name,
            old_value, new_value, changed_by_user_id, changed_by_username, change_reason
        ) VALUES (
            'USERS', TO_CHAR(:NEW.user_id), 'INSERT', 'account_status',
            NULL,
            :NEW.role_name || ' / ' || :NEW.account_status,
            v_actor_id, v_actor_name,
            'User account provisioned'
        );

    ELSIF UPDATING THEN
        IF :OLD.account_status <> :NEW.account_status THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'USERS', TO_CHAR(:NEW.user_id), 'UPDATE', 'account_status',
                :OLD.account_status, :NEW.account_status,
                v_actor_id, v_actor_name,
                'Account status modified for user ' || :NEW.username
            );
        END IF;

        IF :OLD.role_name <> :NEW.role_name THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'USERS', TO_CHAR(:NEW.user_id), 'UPDATE', 'role_name',
                :OLD.role_name, :NEW.role_name,
                v_actor_id, v_actor_name,
                'User role reassigned for user ' || :NEW.username
            );
        END IF;
    END IF;
END;
/

-- =============================================================================
-- TRIGGER 5: Mandatory Audit History for CONSUMPTION_LOGS Modifications
-- Logs every UPDATE (kWh adjustment, validation status) and DELETE.
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_CONSUMPTION_CHANGES
AFTER UPDATE OR DELETE ON CONSUMPTION_LOGS
FOR EACH ROW
DECLARE
    v_actor_id   NUMBER       := PKG_SECURITY_CTX.GET_ACTOR_ID;
    v_actor_name VARCHAR2(60) := PKG_SECURITY_CTX.GET_ACTOR_USERNAME;
BEGIN
    IF UPDATING THEN
        IF NVL(:OLD.kwh_consumed, -1) <> NVL(:NEW.kwh_consumed, -1) THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'CONSUMPTION_LOGS', TO_CHAR(:NEW.log_id), 'UPDATE', 'kwh_consumed',
                TO_CHAR(:OLD.kwh_consumed), TO_CHAR(:NEW.kwh_consumed),
                NVL(:NEW.validated_by_user_id, v_actor_id), v_actor_name,
                'Meter reading adjusted'
            );
        END IF;

        IF :OLD.validation_status <> :NEW.validation_status THEN
            INSERT INTO AUDIT_HISTORY (
                table_name, record_pk, action_type, column_name,
                old_value, new_value, changed_by_user_id, changed_by_username, change_reason
            ) VALUES (
                'CONSUMPTION_LOGS', TO_CHAR(:NEW.log_id), 'UPDATE', 'validation_status',
                :OLD.validation_status, :NEW.validation_status,
                NVL(:NEW.validated_by_user_id, v_actor_id), v_actor_name,
                'Meter reading validation status updated'
            );
        END IF;

    ELSIF DELETING THEN
        INSERT INTO AUDIT_HISTORY (
            table_name, record_pk, action_type, column_name,
            old_value, new_value, changed_by_user_id, changed_by_username, change_reason
        ) VALUES (
            'CONSUMPTION_LOGS', TO_CHAR(:OLD.log_id), 'DELETE', 'kwh_consumed',
            TO_CHAR(:OLD.kwh_consumed), NULL,
            v_actor_id, v_actor_name,
            'Meter reading deleted'
        );
    END IF;
END;
/
