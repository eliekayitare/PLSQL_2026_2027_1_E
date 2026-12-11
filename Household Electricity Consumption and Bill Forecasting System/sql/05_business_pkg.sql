-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 05_business_pkg.sql
-- Purpose  : Core business logic package (PKG_ENERGY_APP) enforcing all 7
--            business rules, role-based access control, tiered tariff billing,
--            budget alerting, EOM forecasting, and formatted DBMS_OUTPUT views.
-- =============================================================================

CREATE OR REPLACE PACKAGE PKG_ENERGY_APP AS
    -- Progressive 3-Tier Billing Calculator (0-15, 15-50, >50 kWh)
    FUNCTION FN_CALC_TIERED_BILL_RWF(
        p_tariff_scheme IN VARCHAR2,
        p_total_kwh     IN NUMBER
    ) RETURN NUMBER;

    -- Consumer: Register appliance on own household
    PROCEDURE REGISTER_APPLIANCE(
        p_username     IN  VARCHAR2,
        p_household_id IN  NUMBER,
        p_name         IN  VARCHAR2,
        p_category     IN  VARCHAR2,
        p_rated_kw     IN  NUMBER,
        p_appliance_id OUT NUMBER
    );

    -- Consumer / Admin: Set monthly kWh & RWF budget with threshold % (default 80)
    PROCEDURE SET_MONTHLY_BUDGET(
        p_username     IN VARCHAR2,
        p_household_id IN NUMBER,
        p_year         IN NUMBER,
        p_month        IN NUMBER,
        p_kwh_limit    IN NUMBER,
        p_rwf_limit    IN NUMBER,
        p_alert_pct    IN NUMBER DEFAULT 80
    );

    -- Consumer / Officer / Admin: Record a validated smart-meter reading
    PROCEDURE RECORD_CONSUMPTION_LOG(
        p_username     IN  VARCHAR2,
        p_meter_id     IN  NUMBER,
        p_timestamp    IN  TIMESTAMP,
        p_kwh          IN  NUMBER,
        p_temp_c       IN  NUMBER   DEFAULT 22.0,
        p_humidity     IN  NUMBER   DEFAULT 65.0,
        p_behavior_cat IN  VARCHAR2 DEFAULT 'Moderate_Usage',
        p_log_id       OUT NUMBER
    );

    -- Billing Officer / Admin ONLY: Update tariff rate (raises -20002 for Consumer)
    PROCEDURE UPDATE_TARIFF_RATE(
        p_username     IN VARCHAR2,
        p_scheme       IN VARCHAR2,
        p_tier_number  IN NUMBER,
        p_new_rate_rwf IN NUMBER
    );

    -- Billing Officer / Admin ONLY: Validate/adjust flagged meter reading
    PROCEDURE VALIDATE_ANOMALY_LOG(
        p_username     IN VARCHAR2,
        p_log_id       IN NUMBER,
        p_new_status   IN VARCHAR2,
        p_adjusted_kwh IN NUMBER DEFAULT NULL
    );

    -- Admin ONLY: Activate, deactivate, suspend user or reassign role
    PROCEDURE SET_USER_STATUS(
        p_username        IN VARCHAR2,
        p_target_username IN VARCHAR2,
        p_new_status      IN VARCHAR2,
        p_new_role        IN VARCHAR2 DEFAULT NULL
    );

    -- Generate progressive 3-tier monthly bill + EOM Linear/Moving-Avg forecast
    PROCEDURE GENERATE_MONTHLY_BILL(
        p_username        IN  VARCHAR2,
        p_household_id    IN  NUMBER,
        p_year            IN  NUMBER,
        p_month           IN  NUMBER,
        p_projected_kwh   OUT NUMBER,
        p_projected_bill  OUT NUMBER,
        p_bill_id         OUT NUMBER
    );

    -- Batch generate monthly bills across all households for a billing month
    PROCEDURE GENERATE_ALL_MONTHLY_BILLS(
        p_username    IN  VARCHAR2,
        p_year        IN  NUMBER,
        p_month       IN  NUMBER,
        p_bills_count OUT NUMBER
    );

    -- Option B / SQL Developer formatted output procedures
    PROCEDURE SHOW_HOUSEHOLD_DASHBOARD(
        p_username     IN VARCHAR2,
        p_household_id IN NUMBER
    );
END PKG_ENERGY_APP;
/

CREATE OR REPLACE PACKAGE BODY PKG_ENERGY_APP AS

    FUNCTION FN_CALC_TIERED_BILL_RWF(
        p_tariff_scheme IN VARCHAR2,
        p_total_kwh     IN NUMBER
    ) RETURN NUMBER IS
        v_r1 NUMBER := 89;
        v_r2 NUMBER := 212;
        v_r3 NUMBER := 249;
        v_kwh NUMBER := GREATEST(NVL(p_total_kwh, 0), 0);
    BEGIN
        FOR t IN (
            SELECT tier_number, rate_per_kwh_rwf
              FROM TARIFF_TIERS
             WHERE tariff_scheme = p_tariff_scheme
               AND is_active = 1
        ) LOOP
            IF t.tier_number = 1 THEN v_r1 := t.rate_per_kwh_rwf;
            ELSIF t.tier_number = 2 THEN v_r2 := t.rate_per_kwh_rwf;
            ELSIF t.tier_number = 3 THEN v_r3 := t.rate_per_kwh_rwf;
            END IF;
        END LOOP;

        RETURN ROUND(
            LEAST(v_kwh, 15) * v_r1 +
            LEAST(GREATEST(v_kwh - 15, 0), 35) * v_r2 +
            GREATEST(v_kwh - 50, 0) * v_r3,
            2
        );
    END FN_CALC_TIERED_BILL_RWF;

    PROCEDURE REGISTER_APPLIANCE(
        p_username     IN  VARCHAR2,
        p_household_id IN  NUMBER,
        p_name         IN  VARCHAR2,
        p_category     IN  VARCHAR2,
        p_rated_kw     IN  NUMBER,
        p_appliance_id OUT NUMBER
    ) IS
        v_uid      NUMBER;
        v_role     VARCHAR2(30);
        v_owner_id NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'CONSUMER,ADMIN', v_uid, v_role);

        SELECT owner_user_id INTO v_owner_id FROM HOUSEHOLDS WHERE household_id = p_household_id;
        IF v_role = 'CONSUMER' AND v_owner_id <> v_uid THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'OWNERSHIP VIOLATION [ORA-20006]: Consumers may only register appliances for their own household.'
            );
        END IF;

        IF p_rated_kw IS NULL OR p_rated_kw <= 0 OR p_rated_kw > 50 THEN
            RAISE_APPLICATION_ERROR(
                -20005,
                'INVALID CONFIG [ORA-20005]: Appliance rated power must be between 0.001 and 50 kW.'
            );
        END IF;

        INSERT INTO APPLIANCES (household_id, appliance_name, appliance_category, rated_kw)
        VALUES (p_household_id, TRIM(p_name), TRIM(p_category), p_rated_kw)
        RETURNING appliance_id INTO p_appliance_id;

        UPDATE HOUSEHOLDS
           SET appliance_count = NVL(appliance_count, 0) + 1
         WHERE household_id = p_household_id;

        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20006, 'HOUSEHOLD NOT FOUND [ORA-20006]: Household ID ' || p_household_id || ' does not exist.');
    END REGISTER_APPLIANCE;

    PROCEDURE SET_MONTHLY_BUDGET(
        p_username     IN VARCHAR2,
        p_household_id IN NUMBER,
        p_year         IN NUMBER,
        p_month        IN NUMBER,
        p_kwh_limit    IN NUMBER,
        p_rwf_limit    IN NUMBER,
        p_alert_pct    IN NUMBER DEFAULT 80
    ) IS
        v_uid       NUMBER;
        v_role      VARCHAR2(30);
        v_owner_id  NUMBER;
        v_cum_kwh   NUMBER := 0;
        v_scheme    VARCHAR2(40);
        v_est_rwf   NUMBER := 0;
        v_actual_pct NUMBER := 0;
        v_alert_yn  CHAR(1) := 'N';
        v_budget_id NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'CONSUMER,ADMIN', v_uid, v_role);

        SELECT owner_user_id INTO v_owner_id FROM HOUSEHOLDS WHERE household_id = p_household_id;
        IF v_role = 'CONSUMER' AND v_owner_id <> v_uid THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'OWNERSHIP VIOLATION [ORA-20006]: Consumers may only configure budgets for their own household.'
            );
        END IF;

        IF p_kwh_limit <= 0 OR p_rwf_limit <= 0 OR p_alert_pct NOT BETWEEN 10 AND 100 THEN
            RAISE_APPLICATION_ERROR(
                -20005,
                'INVALID BUDGET [ORA-20005]: Budget limits must be positive and alert threshold between 10% and 100%.'
            );
        END IF;

        SELECT NVL(SUM(kwh_consumed), 0)
          INTO v_cum_kwh
          FROM CONSUMPTION_LOGS
         WHERE household_id = p_household_id
           AND EXTRACT(YEAR FROM reading_timestamp) = p_year
           AND reading_month = p_month;

        SELECT tariff_scheme INTO v_scheme
          FROM SMART_METERS
         WHERE household_id = p_household_id
           AND ROWNUM = 1;

        v_est_rwf    := FN_CALC_TIERED_BILL_RWF(v_scheme, v_cum_kwh);
        v_actual_pct := ROUND((v_cum_kwh / p_kwh_limit) * 100, 2);
        IF v_actual_pct >= p_alert_pct THEN
            v_alert_yn := 'Y';
        END IF;

        MERGE INTO HOUSEHOLD_BUDGETS b
        USING (SELECT p_household_id AS hh, p_year AS yr, p_month AS mo FROM DUAL) src
           ON (b.household_id = src.hh AND b.billing_year = src.yr AND b.billing_month = src.mo)
        WHEN MATCHED THEN UPDATE SET
            b.budget_kwh_limit        = p_kwh_limit,
            b.budget_amount_rwf_limit = p_rwf_limit,
            b.alert_threshold_pct     = p_alert_pct,
            b.cumulative_kwh          = v_cum_kwh,
            b.estimated_amount_rwf    = v_est_rwf,
            b.alert_triggered_yn      = v_alert_yn,
            b.updated_at              = SYSTIMESTAMP
        WHEN NOT MATCHED THEN INSERT (
            household_id, billing_year, billing_month,
            budget_kwh_limit, budget_amount_rwf_limit, alert_threshold_pct,
            cumulative_kwh, estimated_amount_rwf, alert_triggered_yn
        ) VALUES (
            p_household_id, p_year, p_month,
            p_kwh_limit, p_rwf_limit, p_alert_pct,
            v_cum_kwh, v_est_rwf, v_alert_yn
        );

        SELECT budget_id INTO v_budget_id
          FROM HOUSEHOLD_BUDGETS
         WHERE household_id = p_household_id AND billing_year = p_year AND billing_month = p_month;

        IF v_actual_pct >= p_alert_pct THEN
            INSERT INTO BUDGET_ALERTS (
                household_id, budget_id, billing_year, billing_month,
                alert_type, threshold_pct, actual_pct, current_kwh, budget_kwh_limit, alert_message
            )
            SELECT p_household_id, v_budget_id, p_year, p_month,
                   CASE WHEN v_actual_pct >= 100 THEN 'BUDGET_EXCEEDED_100' ELSE 'BUDGET_THRESHOLD_80' END,
                   p_alert_pct, v_actual_pct, v_cum_kwh, p_kwh_limit,
                   'Budget alert: Usage (' || TO_CHAR(v_cum_kwh, 'FM99990.00') || ' kWh) is at ' ||
                   TO_CHAR(v_actual_pct, 'FM990.0') || '% of ' || TO_CHAR(p_kwh_limit, 'FM99990.00') || ' kWh limit.'
              FROM DUAL
             WHERE NOT EXISTS (
                 SELECT 1 FROM BUDGET_ALERTS
                  WHERE household_id = p_household_id
                    AND billing_year = p_year
                    AND billing_month = p_month
                    AND alert_type = CASE WHEN v_actual_pct >= 100 THEN 'BUDGET_EXCEEDED_100' ELSE 'BUDGET_THRESHOLD_80' END
             );
        END IF;

        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20006, 'NOT FOUND [ORA-20006]: Household or meter not found for ID ' || p_household_id || '.');
    END SET_MONTHLY_BUDGET;

    PROCEDURE RECORD_CONSUMPTION_LOG(
        p_username     IN  VARCHAR2,
        p_meter_id     IN  NUMBER,
        p_timestamp    IN  TIMESTAMP,
        p_kwh          IN  NUMBER,
        p_temp_c       IN  NUMBER   DEFAULT 22.0,
        p_humidity     IN  NUMBER   DEFAULT 65.0,
        p_behavior_cat IN  VARCHAR2 DEFAULT 'Moderate_Usage',
        p_log_id       OUT NUMBER
    ) IS
        v_uid         NUMBER;
        v_role        VARCHAR2(30);
        v_hh_id       NUMBER;
        v_owner_id    NUMBER;
        v_hr          NUMBER;
        v_mo          NUMBER;
        v_dow         NUMBER;
        v_season      VARCHAR2(20);
        v_is_wknd     NUMBER;
        v_is_peak     NUMBER;
        v_dup_cnt     NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'CONSUMER,BILLING_OFFICER,ADMIN', v_uid, v_role);

        SELECT sm.household_id, h.owner_user_id
          INTO v_hh_id, v_owner_id
          FROM SMART_METERS sm
          JOIN HOUSEHOLDS h ON h.household_id = sm.household_id
         WHERE sm.meter_id = p_meter_id;

        IF v_role = 'CONSUMER' AND v_owner_id <> v_uid THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'OWNERSHIP VIOLATION [ORA-20006]: Consumers cannot submit readings for another household''s meter.'
            );
        END IF;

        -- Business Rule 7: Duplicate Timestamp Prevention with clear error
        SELECT COUNT(*) INTO v_dup_cnt
          FROM CONSUMPTION_LOGS
         WHERE meter_id = p_meter_id
           AND reading_timestamp = p_timestamp;

        IF v_dup_cnt > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'DUPLICATE TIMESTAMP [ORA-20004]: Meter ID ' || p_meter_id || ' already has a reading for ' ||
                TO_CHAR(p_timestamp, 'YYYY-MM-DD HH24:MI:SS') || '.'
            );
        END IF;

        v_hr      := EXTRACT(HOUR FROM p_timestamp);
        v_mo      := EXTRACT(MONTH FROM p_timestamp);
        v_dow     := MOD(TRUNC(p_timestamp) - TRUNC(p_timestamp, 'IW'), 7);
        v_is_wknd := CASE WHEN v_dow IN (5, 6) THEN 1 ELSE 0 END;
        v_is_peak := CASE WHEN v_hr BETWEEN 17 AND 21 THEN 1 ELSE 0 END;
        v_season  := CASE
            WHEN v_mo IN (12, 1, 2) THEN 'Winter'
            WHEN v_mo IN (3, 4, 5)  THEN 'Spring'
            WHEN v_mo IN (6, 7, 8)  THEN 'Summer'
            ELSE 'Autumn'
        END;

        INSERT INTO CONSUMPTION_LOGS (
            meter_id, household_id, reading_timestamp, reading_hour, day_of_week,
            reading_month, is_weekend, season, kwh_consumed, temperature_c,
            humidity_percent, is_peak_hour, behavior_category, validation_status,
            validated_by_user_id
        ) VALUES (
            p_meter_id, v_hh_id, p_timestamp, v_hr, v_dow,
            v_mo, v_is_wknd, v_season, p_kwh, p_temp_c,
            p_humidity, v_is_peak, p_behavior_cat, 'VALID', v_uid
        ) RETURNING log_id INTO p_log_id;

        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20006, 'METER NOT FOUND [ORA-20006]: Smart meter ID ' || p_meter_id || ' does not exist.');
    END RECORD_CONSUMPTION_LOG;

    PROCEDURE UPDATE_TARIFF_RATE(
        p_username     IN VARCHAR2,
        p_scheme       IN VARCHAR2,
        p_tier_number  IN NUMBER,
        p_new_rate_rwf IN NUMBER
    ) IS
        v_uid  NUMBER;
        v_role VARCHAR2(30);
    BEGIN
        -- Business Rule 5: Only Utility Billing Officers and System Administrators
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'BILLING_OFFICER,ADMIN', v_uid, v_role);

        IF p_new_rate_rwf IS NULL OR p_new_rate_rwf <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20005,
                'INVALID TARIFF [ORA-20005]: Tariff rate per kWh must be strictly positive.'
            );
        END IF;

        UPDATE TARIFF_TIERS
           SET rate_per_kwh_rwf   = p_new_rate_rwf,
               updated_by_user_id = v_uid,
               updated_at         = SYSTIMESTAMP
         WHERE tariff_scheme = p_scheme
           AND tier_number   = p_tier_number;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'TARIFF NOT FOUND [ORA-20006]: No tariff found for scheme "' || p_scheme || '" tier ' || p_tier_number || '.'
            );
        END IF;

        COMMIT;
    END UPDATE_TARIFF_RATE;

    PROCEDURE VALIDATE_ANOMALY_LOG(
        p_username     IN VARCHAR2,
        p_log_id       IN NUMBER,
        p_new_status   IN VARCHAR2,
        p_adjusted_kwh IN NUMBER DEFAULT NULL
    ) IS
        v_uid  NUMBER;
        v_role VARCHAR2(30);
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'BILLING_OFFICER,ADMIN', v_uid, v_role);

        IF p_new_status NOT IN ('VALID', 'FLAGGED_ANOMALY', 'VERIFIED') THEN
            RAISE_APPLICATION_ERROR(-20005, 'INVALID STATUS [ORA-20005]: Validation status must be VALID, FLAGGED_ANOMALY, or VERIFIED.');
        END IF;

        UPDATE CONSUMPTION_LOGS
           SET validation_status    = p_new_status,
               kwh_consumed         = NVL(p_adjusted_kwh, kwh_consumed),
               validated_by_user_id = v_uid
         WHERE log_id = p_log_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20006, 'LOG NOT FOUND [ORA-20006]: Consumption log ID ' || p_log_id || ' not found.');
        END IF;

        COMMIT;
    END VALIDATE_ANOMALY_LOG;

    PROCEDURE SET_USER_STATUS(
        p_username        IN VARCHAR2,
        p_target_username IN VARCHAR2,
        p_new_status      IN VARCHAR2,
        p_new_role        IN VARCHAR2 DEFAULT NULL
    ) IS
        v_uid  NUMBER;
        v_role VARCHAR2(30);
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'ADMIN', v_uid, v_role);

        IF p_new_status NOT IN ('ACTIVE', 'INACTIVE', 'SUSPENDED') THEN
            RAISE_APPLICATION_ERROR(-20005, 'INVALID STATUS [ORA-20005]: Account status must be ACTIVE, INACTIVE, or SUSPENDED.');
        END IF;

        UPDATE USERS
           SET account_status = p_new_status,
               role_name      = NVL(p_new_role, role_name),
               updated_at     = SYSTIMESTAMP
         WHERE LOWER(username) = LOWER(TRIM(p_target_username));

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20006, 'USER NOT FOUND [ORA-20006]: Target user "' || p_target_username || '" not found.');
        END IF;

        COMMIT;
    END SET_USER_STATUS;

    PROCEDURE GENERATE_MONTHLY_BILL(
        p_username        IN  VARCHAR2,
        p_household_id    IN  NUMBER,
        p_year            IN  NUMBER,
        p_month           IN  NUMBER,
        p_projected_kwh   OUT NUMBER,
        p_projected_bill  OUT NUMBER,
        p_bill_id         OUT NUMBER
    ) IS
        v_uid        NUMBER;
        v_role       VARCHAR2(30);
        v_scheme     VARCHAR2(40);
        v_total_kwh  NUMBER := 0;
        v_days_obs   NUMBER := 0;
        v_days_in_mo NUMBER := 30;
        v_t1_kwh     NUMBER := 0;
        v_t2_kwh     NUMBER := 0;
        v_t3_kwh     NUMBER := 0;
        v_r1         NUMBER := 89;
        v_r2         NUMBER := 212;
        v_r3         NUMBER := 249;
        v_c1         NUMBER := 0;
        v_c2         NUMBER := 0;
        v_c3         NUMBER := 0;
        v_tot_bill   NUMBER := 0;
        v_avg_daily  NUMBER := 0;
        v_bdg_kwh    NUMBER;
        v_bdg_id     NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'CONSUMER,BILLING_OFFICER,ADMIN', v_uid, v_role);

        SELECT tariff_scheme INTO v_scheme
          FROM SMART_METERS
         WHERE household_id = p_household_id AND ROWNUM = 1;

        FOR t IN (
            SELECT tier_number, rate_per_kwh_rwf
              FROM TARIFF_TIERS
             WHERE tariff_scheme = v_scheme AND is_active = 1
        ) LOOP
            IF t.tier_number = 1 THEN v_r1 := t.rate_per_kwh_rwf;
            ELSIF t.tier_number = 2 THEN v_r2 := t.rate_per_kwh_rwf;
            ELSIF t.tier_number = 3 THEN v_r3 := t.rate_per_kwh_rwf;
            END IF;
        END LOOP;

        SELECT NVL(SUM(kwh_consumed), 0), COUNT(DISTINCT TRUNC(reading_timestamp))
          INTO v_total_kwh, v_days_obs
          FROM CONSUMPTION_LOGS
         WHERE household_id = p_household_id
           AND EXTRACT(YEAR FROM reading_timestamp) = p_year
           AND reading_month = p_month;

        v_days_in_mo := EXTRACT(DAY FROM LAST_DAY(TO_DATE(p_year || '-' || LPAD(p_month, 2, '0') || '-01', 'YYYY-MM-DD')));

        -- Moving-average daily run rate projected to month-end
        IF v_days_obs > 0 THEN
            v_avg_daily     := v_total_kwh / v_days_obs;
            p_projected_kwh := ROUND(v_avg_daily * v_days_in_mo, 4);
        ELSE
            p_projected_kwh := 0;
        END IF;

        v_t1_kwh := LEAST(v_total_kwh, 15);
        v_t2_kwh := LEAST(GREATEST(v_total_kwh - 15, 0), 35);
        v_t3_kwh := GREATEST(v_total_kwh - 50, 0);

        v_c1 := ROUND(v_t1_kwh * v_r1, 2);
        v_c2 := ROUND(v_t2_kwh * v_r2, 2);
        v_c3 := ROUND(v_t3_kwh * v_r3, 2);
        v_tot_bill := v_c1 + v_c2 + v_c3;
        p_projected_bill := FN_CALC_TIERED_BILL_RWF(v_scheme, p_projected_kwh);

        MERGE INTO MONTHLY_BILLS b
        USING (SELECT p_household_id AS hh, p_year AS yr, p_month AS mo FROM DUAL) s
           ON (b.household_id = s.hh AND b.billing_year = s.yr AND b.billing_month = s.mo)
        WHEN MATCHED THEN UPDATE SET
            b.total_kwh              = v_total_kwh,
            b.tier1_kwh              = v_t1_kwh,
            b.tier2_kwh              = v_t2_kwh,
            b.tier3_kwh              = v_t3_kwh,
            b.tier1_charge_rwf       = v_c1,
            b.tier2_charge_rwf       = v_c2,
            b.tier3_charge_rwf       = v_c3,
            b.total_bill_rwf         = v_tot_bill,
            b.projected_eom_kwh      = p_projected_kwh,
            b.projected_eom_bill_rwf = p_projected_bill,
            b.generated_at           = SYSTIMESTAMP
        WHEN NOT MATCHED THEN INSERT (
            household_id, billing_year, billing_month,
            total_kwh, tier1_kwh, tier2_kwh, tier3_kwh,
            tier1_charge_rwf, tier2_charge_rwf, tier3_charge_rwf,
            total_bill_rwf, projected_eom_kwh, projected_eom_bill_rwf, bill_status
        ) VALUES (
            p_household_id, p_year, p_month,
            v_total_kwh, v_t1_kwh, v_t2_kwh, v_t3_kwh,
            v_c1, v_c2, v_c3,
            v_tot_bill, p_projected_kwh, p_projected_bill, 'ESTIMATED'
        );

        SELECT bill_id INTO p_bill_id
          FROM MONTHLY_BILLS
         WHERE household_id = p_household_id AND billing_year = p_year AND billing_month = p_month;

        -- Surface predictive warning into BUDGET_ALERTS if EOM projection exceeds configured budget
        BEGIN
            SELECT budget_id, budget_kwh_limit
              INTO v_bdg_id, v_bdg_kwh
              FROM HOUSEHOLD_BUDGETS
             WHERE household_id = p_household_id AND billing_year = p_year AND billing_month = p_month;

            IF p_projected_kwh > v_bdg_kwh THEN
                INSERT INTO BUDGET_ALERTS (
                    household_id, budget_id, billing_year, billing_month,
                    alert_type, threshold_pct, actual_pct, current_kwh, budget_kwh_limit, alert_message
                )
                SELECT p_household_id, v_bdg_id, p_year, p_month,
                       'FORECAST_OVERRUN', 100, ROUND((p_projected_kwh / v_bdg_kwh) * 100, 2),
                       v_total_kwh, v_bdg_kwh,
                       'FORECAST WARNING: Projected EOM usage (' || TO_CHAR(p_projected_kwh, 'FM99990.00') ||
                       ' kWh, est. ' || TO_CHAR(p_projected_bill, 'FM999,990') || ' RWF) exceeds monthly budget (' ||
                       TO_CHAR(v_bdg_kwh, 'FM99990.00') || ' kWh).'
                  FROM DUAL
                 WHERE NOT EXISTS (
                     SELECT 1 FROM BUDGET_ALERTS
                      WHERE household_id = p_household_id AND billing_year = p_year
                        AND billing_month = p_month AND alert_type = 'FORECAST_OVERRUN'
                 );
            END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;

        COMMIT;
    END GENERATE_MONTHLY_BILL;

    PROCEDURE GENERATE_ALL_MONTHLY_BILLS(
        p_username    IN  VARCHAR2,
        p_year        IN  NUMBER,
        p_month       IN  NUMBER,
        p_bills_count OUT NUMBER
    ) IS
        v_uid      NUMBER;
        v_role     VARCHAR2(30);
        v_proj_kwh NUMBER;
        v_proj_rwf NUMBER;
        v_bill_id  NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'BILLING_OFFICER,ADMIN', v_uid, v_role);
        p_bills_count := 0;

        FOR hh IN (
            SELECT DISTINCT household_id
              FROM CONSUMPTION_LOGS
             WHERE EXTRACT(YEAR FROM reading_timestamp) = p_year
               AND reading_month = p_month
        ) LOOP
            GENERATE_MONTHLY_BILL(p_username, hh.household_id, p_year, p_month, v_proj_kwh, v_proj_rwf, v_bill_id);
            p_bills_count := p_bills_count + 1;
        END LOOP;
    END GENERATE_ALL_MONTHLY_BILLS;

    PROCEDURE SHOW_HOUSEHOLD_DASHBOARD(
        p_username     IN VARCHAR2,
        p_household_id IN NUMBER
    ) IS
        v_uid     NUMBER;
        v_role    VARCHAR2(30);
        v_hh      HOUSEHOLDS%ROWTYPE;
        v_tot_kwh NUMBER;
        v_cnt     NUMBER;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'CONSUMER,BILLING_OFFICER,ADMIN', v_uid, v_role);
        SELECT * INTO v_hh FROM HOUSEHOLDS WHERE household_id = p_household_id;
        SELECT COUNT(*), NVL(SUM(kwh_consumed), 0)
          INTO v_cnt, v_tot_kwh
          FROM CONSUMPTION_LOGS
         WHERE household_id = p_household_id;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('HOUSEHOLD DASHBOARD | ID #' || v_hh.household_id || ' (Ext Cust ' || v_hh.external_customer_id || ')');
        DBMS_OUTPUT.PUT_LINE('Type: ' || v_hh.customer_type || ' | Zone: ' || v_hh.neighborhood_zone || ' | Contract: ' || v_hh.contract_type);
        DBMS_OUTPUT.PUT_LINE('Size: ' || v_hh.household_size || ' | Area: ' || v_hh.home_area_sqft || ' sqft | EV: ' || v_hh.has_ev || ' | Solar: ' || v_hh.has_solar_panel);
        DBMS_OUTPUT.PUT_LINE('Readings Count: ' || v_cnt || ' | Cumulative Recorded kWh: ' || TO_CHAR(v_tot_kwh, 'FM99990.00'));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END SHOW_HOUSEHOLD_DASHBOARD;

END PKG_ENERGY_APP;
/
