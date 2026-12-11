-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 04_etl_cleaning_pkg.sql
-- Purpose  : Staging ETL and Data Cleaning package (PKG_ENERGY_ETL).
--            Detects missing values, invalid formats, duplicates, outliers,
--            and unit mismatches; standardizes cleanable units (Wh->kWh, F->C);
--            routes invalid rows to ETL_REJECTION_LOG with reasons; uses
--            explicit cursors + BULK COLLECT + FORALL SAVE EXCEPTIONS.
-- =============================================================================

CREATE OR REPLACE PACKAGE PKG_ENERGY_ETL AS
    PROCEDURE CREATE_BATCH(
        p_username    IN  VARCHAR2,
        p_batch_name  IN  VARCHAR2,
        p_source_file IN  VARCHAR2,
        p_batch_id    OUT NUMBER
    );

    PROCEDURE PROCESS_STAGING_BATCH(
        p_username IN VARCHAR2,
        p_batch_id IN NUMBER
    );

    PROCEDURE PRINT_BATCH_REPORT(
        p_batch_id IN NUMBER
    );
END PKG_ENERGY_ETL;
/

CREATE OR REPLACE PACKAGE BODY PKG_ENERGY_ETL AS

    -- Helper: Safe numeric parser (returns NULL on non-numeric instead of raising)
    FUNCTION TRY_TO_NUMBER(p_str IN VARCHAR2) RETURN NUMBER IS
        v_clean VARCHAR2(100);
    BEGIN
        IF p_str IS NULL OR TRIM(p_str) IS NULL THEN
            RETURN NULL;
        END IF;
        v_clean := TRIM(p_str);
        RETURN TO_NUMBER(v_clean);
    EXCEPTION
        WHEN VALUE_ERROR THEN
            RETURN NULL;
    END TRY_TO_NUMBER;

    -- Helper: Safe timestamp parser supporting ISO and slash formats
    FUNCTION TRY_TO_TIMESTAMP(p_str IN VARCHAR2) RETURN TIMESTAMP IS
        v_clean VARCHAR2(100);
    BEGIN
        IF p_str IS NULL OR TRIM(p_str) IS NULL THEN
            RETURN NULL;
        END IF;
        v_clean := TRIM(p_str);
        RETURN TO_TIMESTAMP(v_clean, 'YYYY-MM-DD HH24:MI:SS');
    EXCEPTION
        WHEN OTHERS THEN
            BEGIN
                RETURN TO_TIMESTAMP(v_clean, 'YYYY/MM/DD HH24:MI:SS');
            EXCEPTION
                WHEN OTHERS THEN
                    RETURN NULL;
            END;
    END TRY_TO_TIMESTAMP;

    PROCEDURE CREATE_BATCH(
        p_username    IN  VARCHAR2,
        p_batch_name  IN  VARCHAR2,
        p_source_file IN  VARCHAR2,
        p_batch_id    OUT NUMBER
    ) IS
        v_uid  NUMBER;
        v_role VARCHAR2(30);
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'ADMIN,BILLING_OFFICER', v_uid, v_role);

        INSERT INTO ETL_BATCH_SUMMARY (batch_name, source_file, executed_by_user_id, status)
        VALUES (p_batch_name, p_source_file, v_uid, 'RUNNING')
        RETURNING batch_id INTO p_batch_id;

        COMMIT;
    END CREATE_BATCH;

    -- Ensures every valid customer_id in the batch has a USER, HOUSEHOLD, and SMART_METER
    PROCEDURE PROVISION_HOUSEHOLDS_FOR_BATCH(p_batch_id IN NUMBER) IS
        CURSOR c_cust IS
            SELECT
                TO_NUMBER(TRIM(raw_customer_id)) AS ext_cust_id,
                MAX(CASE WHEN raw_customer_type IN ('Residential', 'Small_Commercial', 'Medium_Commercial')
                         THEN raw_customer_type ELSE 'Residential' END) AS cust_type,
                ROUND(AVG(NVL(TRY_TO_NUMBER(raw_age), 35))) AS avg_age,
                ROUND(AVG(NVL(TRY_TO_NUMBER(raw_monthly_income_usd), 2000)), 2) AS avg_income,
                ROUND(AVG(NVL(TRY_TO_NUMBER(raw_household_size), 4))) AS avg_hh_size,
                ROUND(AVG(NVL(TRY_TO_NUMBER(raw_home_area_sqft), 1200)), 2) AS avg_area,
                ROUND(AVG(NVL(TRY_TO_NUMBER(raw_appliance_count), 10))) AS avg_apps,
                MAX(CASE WHEN TRIM(raw_has_solar_panel) = '1' THEN 1 ELSE 0 END) AS has_solar,
                MAX(CASE WHEN TRIM(raw_has_ev) = '1' THEN 1 ELSE 0 END) AS has_ev,
                MAX(CASE WHEN raw_contract_type IN ('Basic', 'Green_Energy', 'Premium_Service')
                         THEN raw_contract_type ELSE 'Basic' END) AS contract_type,
                MAX(CASE WHEN raw_tariff_scheme IN ('Flat', 'Time_of_Use', 'Peak_Valley', 'Dynamic_Pricing')
                         THEN raw_tariff_scheme ELSE 'Flat' END) AS tariff_scheme
            FROM STAGING_RAW_ENERGY
            WHERE batch_id = p_batch_id
              AND process_status = 'PENDING'
              AND REGEXP_LIKE(TRIM(raw_customer_id), '^\d+$')
            GROUP BY TO_NUMBER(TRIM(raw_customer_id));

        v_user_id  NUMBER;
        v_hh_id    NUMBER;
        v_uname    VARCHAR2(60);
        v_max_kwh  NUMBER(8,3);
    BEGIN
        FOR rec IN c_cust LOOP
            v_uname := 'citizen_' || rec.ext_cust_id;

            -- Create or fetch CONSUMER user
            BEGIN
                SELECT user_id INTO v_user_id FROM USERS WHERE username = v_uname;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    INSERT INTO USERS (username, full_name, email, role_name, account_status)
                    VALUES (v_uname, 'Household Customer ' || rec.ext_cust_id,
                            v_uname || '@energy.rw', 'CONSUMER', 'ACTIVE')
                    RETURNING user_id INTO v_user_id;
            END;

            -- Create or fetch HOUSEHOLD
            BEGIN
                SELECT household_id INTO v_hh_id
                  FROM HOUSEHOLDS
                 WHERE external_customer_id = rec.ext_cust_id;

                -- Upgrade has_ev / has_solar if observed in new batch
                IF rec.has_ev = 1 OR rec.has_solar = 1 THEN
                    UPDATE HOUSEHOLDS
                       SET has_ev          = GREATEST(has_ev, rec.has_ev),
                           has_solar_panel = GREATEST(has_solar_panel, rec.has_solar)
                     WHERE household_id = v_hh_id;
                END IF;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    INSERT INTO HOUSEHOLDS (
                        external_customer_id, owner_user_id, customer_type, age,
                        monthly_income_usd, household_size, home_area_sqft,
                        appliance_count, has_solar_panel, has_ev, contract_type, neighborhood_zone
                    ) VALUES (
                        rec.ext_cust_id, v_user_id, rec.cust_type,
                        LEAST(GREATEST(rec.avg_age, 18), 120),
                        GREATEST(rec.avg_income, 0),
                        LEAST(GREATEST(rec.avg_hh_size, 1), 30),
                        GREATEST(rec.avg_area, 100),
                        GREATEST(rec.avg_apps, 0),
                        rec.has_solar, rec.has_ev, rec.contract_type,
                        CASE MOD(rec.ext_cust_id, 4)
                            WHEN 0 THEN 'Kigali_Gasabo'
                            WHEN 1 THEN 'Kigali_Kicukiro'
                            WHEN 2 THEN 'Kigali_Nyarugenge'
                            ELSE 'Secondary_Urban'
                        END
                    ) RETURNING household_id INTO v_hh_id;
            END;

            -- Create SMART_METER if missing
            v_max_kwh := CASE WHEN rec.cust_type = 'Medium_Commercial' THEN 25.000 ELSE 15.000 END;
            BEGIN
                INSERT INTO SMART_METERS (household_id, meter_serial, tariff_scheme, max_hourly_kwh, meter_status)
                SELECT v_hh_id, 'MTR-' || rec.ext_cust_id, rec.tariff_scheme, v_max_kwh, 'ACTIVE'
                  FROM DUAL
                 WHERE NOT EXISTS (SELECT 1 FROM SMART_METERS WHERE household_id = v_hh_id);
            END;
        END LOOP;
    END PROVISION_HOUSEHOLDS_FOR_BATCH;

    PROCEDURE PROCESS_STAGING_BATCH(
        p_username IN VARCHAR2,
        p_batch_id IN NUMBER
    ) IS
        v_uid  NUMBER;
        v_role VARCHAR2(30);

        CURSOR c_pending IS
            SELECT *
              FROM STAGING_RAW_ENERGY
             WHERE batch_id = p_batch_id
               AND process_status = 'PENDING'
             ORDER BY staging_id;

        TYPE t_stg_tab IS TABLE OF STAGING_RAW_ENERGY%ROWTYPE;
        v_rows t_stg_tab;

        -- Cache maps for fast in-memory lookup during batch cleaning
        TYPE t_num_map IS TABLE OF NUMBER INDEX BY VARCHAR2(64);
        v_cust_hh_map    t_num_map;
        v_hh_meter_map   t_num_map;
        v_meter_max_map  t_num_map;
        v_seen_keys      t_num_map;

        -- Bulk DML collections
        TYPE t_log_tab IS TABLE OF CONSUMPTION_LOGS%ROWTYPE INDEX BY PLS_INTEGER;
        TYPE t_rej_tab IS TABLE OF ETL_REJECTION_LOG%ROWTYPE INDEX BY PLS_INTEGER;
        TYPE t_id_tab  IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
        TYPE t_str_tab IS TABLE OF VARCHAR2(20) INDEX BY PLS_INTEGER;

        v_logs         t_log_tab;
        v_rejects      t_rej_tab;
        v_upd_stg_ids  t_id_tab;
        v_upd_statuses t_str_tab;

        v_log_idx NUMBER;
        v_rej_idx NUMBER;
        v_upd_idx NUMBER;

        -- Counters
        v_total_rows       NUMBER := 0;
        v_valid_rows       NUMBER := 0;
        v_standardized     NUMBER := 0;
        v_rejected_rows    NUMBER := 0;
        v_missing_cnt      NUMBER := 0;
        v_format_cnt       NUMBER := 0;
        v_dup_cnt          NUMBER := 0;
        v_outlier_cnt      NUMBER := 0;
        v_unit_cnt         NUMBER := 0;

        -- Working variables per row
        v_cust_num         NUMBER;
        v_hh_id            NUMBER;
        v_meter_id         NUMBER;
        v_max_kwh          NUMBER;
        v_ts               TIMESTAMP;
        v_kwh              NUMBER;
        v_unit_upper       VARCHAR2(20);
        v_temp_str         VARCHAR2(30);
        v_temp_c           NUMBER;
        v_humidity         NUMBER;
        v_season           VARCHAR2(20);
        v_behavior         VARCHAR2(40);
        v_dup_key          VARCHAR2(80);
        v_exists_db        NUMBER;
        v_rej_code         VARCHAR2(40);
        v_rej_reason       VARCHAR2(500);
        v_is_std           BOOLEAN;
        v_dml_errors       NUMBER;

        e_forall_dml EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_forall_dml, -24381);

        PROCEDURE ADD_REJECT(
            p_stg    IN STAGING_RAW_ENERGY%ROWTYPE,
            p_code   IN VARCHAR2,
            p_reason IN VARCHAR2
        ) IS
        BEGIN
            v_rej_idx := v_rej_idx + 1;
            v_rejects(v_rej_idx).rejection_id        := NULL;
            v_rejects(v_rej_idx).batch_id            := p_batch_id;
            v_rejects(v_rej_idx).staging_id          := p_stg.staging_id;
            v_rejects(v_rej_idx).raw_record_id       := p_stg.raw_record_id;
            v_rejects(v_rej_idx).raw_customer_id     := p_stg.raw_customer_id;
            v_rejects(v_rej_idx).raw_timestamp       := p_stg.raw_timestamp;
            v_rejects(v_rej_idx).raw_consumption_kwh := p_stg.raw_consumption_kwh;
            v_rejects(v_rej_idx).rejection_code      := p_code;
            v_rejects(v_rej_idx).rejection_reason    := p_reason;
            v_rejects(v_rej_idx).raw_payload         := SUBSTR(
                'rec=' || p_stg.raw_record_id || ',cust=' || p_stg.raw_customer_id ||
                ',ts=' || p_stg.raw_timestamp || ',kwh=' || p_stg.raw_consumption_kwh ||
                ',unit=' || p_stg.raw_unit_code || ',temp=' || p_stg.raw_temperature_c ||
                ',hum=' || p_stg.raw_humidity_percent, 1, 2000
            );
            v_rejects(v_rej_idx).rejected_at := SYSTIMESTAMP;

            v_upd_idx := v_upd_idx + 1;
            v_upd_stg_ids(v_upd_idx)  := p_stg.staging_id;
            v_upd_statuses(v_upd_idx) := 'REJECTED';

            v_rejected_rows := v_rejected_rows + 1;
            IF p_code = 'MISSING_VALUE' THEN v_missing_cnt := v_missing_cnt + 1;
            ELSIF p_code = 'FORMAT_ERROR' THEN v_format_cnt := v_format_cnt + 1;
            ELSIF p_code = 'DUPLICATE_READING' THEN v_dup_cnt := v_dup_cnt + 1;
            ELSIF p_code IN ('OUTLIER_SPIKE', 'OUTLIER_ENV') THEN v_outlier_cnt := v_outlier_cnt + 1;
            ELSIF p_code = 'UNIT_MISMATCH' THEN v_unit_cnt := v_unit_cnt + 1;
            END IF;
        END ADD_REJECT;
    BEGIN
        PKG_SECURITY_CTX.REQUIRE_ACTIVE_ROLE(p_username, 'ADMIN,BILLING_OFFICER', v_uid, v_role);

        -- Step 1: Provision normalized households & meters for valid new customer IDs
        PROVISION_HOUSEHOLDS_FOR_BATCH(p_batch_id);

        -- Step 2: Load lookup caches into memory
        FOR m IN (
            SELECT h.external_customer_id, h.household_id, sm.meter_id, sm.max_hourly_kwh
              FROM HOUSEHOLDS h
              JOIN SMART_METERS sm ON sm.household_id = h.household_id
        ) LOOP
            v_cust_hh_map(TO_CHAR(m.external_customer_id))  := m.household_id;
            v_hh_meter_map(TO_CHAR(m.household_id))         := m.meter_id;
            v_meter_max_map(TO_CHAR(m.meter_id))            := m.max_hourly_kwh;
        END LOOP;

        -- Step 3: Process staging rows in BULK COLLECT chunks of 500
        OPEN c_pending;
        LOOP
            FETCH c_pending BULK COLLECT INTO v_rows LIMIT 500;
            EXIT WHEN v_rows.COUNT = 0;

            v_logs.DELETE;
            v_rejects.DELETE;
            v_upd_stg_ids.DELETE;
            v_upd_statuses.DELETE;
            v_log_idx := 0;
            v_rej_idx := 0;
            v_upd_idx := 0;

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_total_rows := v_total_rows + 1;
                v_rej_code   := NULL;
                v_rej_reason := NULL;
                v_is_std     := FALSE;

                -- 1) Check Missing Critical Values
                IF TRIM(v_rows(i).raw_customer_id) IS NULL
                   OR TRIM(v_rows(i).raw_timestamp) IS NULL
                   OR TRIM(v_rows(i).raw_consumption_kwh) IS NULL THEN
                    ADD_REJECT(v_rows(i), 'MISSING_VALUE',
                        'Missing mandatory field(s): customer_id, timestamp, or consumption_kwh is NULL/empty.');
                    CONTINUE;
                END IF;

                -- 2) Check Format Validity (Customer ID & Timestamp)
                v_cust_num := TRY_TO_NUMBER(v_rows(i).raw_customer_id);
                v_ts       := TRY_TO_TIMESTAMP(v_rows(i).raw_timestamp);
                IF v_cust_num IS NULL OR v_ts IS NULL THEN
                    ADD_REJECT(v_rows(i), 'FORMAT_ERROR',
                        'Invalid customer_id ("' || v_rows(i).raw_customer_id || '") or malformed timestamp ("' ||
                        v_rows(i).raw_timestamp || '", expected YYYY-MM-DD HH24:MI:SS).');
                    CONTINUE;
                END IF;

                IF NOT v_cust_hh_map.EXISTS(TO_CHAR(v_cust_num)) THEN
                    ADD_REJECT(v_rows(i), 'FORMAT_ERROR',
                        'Customer ID ' || v_cust_num || ' has no valid household/meter profile.');
                    CONTINUE;
                END IF;

                v_hh_id    := v_cust_hh_map(TO_CHAR(v_cust_num));
                v_meter_id := v_hh_meter_map(TO_CHAR(v_hh_id));
                v_max_kwh  := v_meter_max_map(TO_CHAR(v_meter_id));

                -- 3) Parse Consumption & Handle Mismatched Units
                v_unit_upper := UPPER(NVL(TRIM(v_rows(i).raw_unit_code), 'KWH'));
                v_kwh        := TRY_TO_NUMBER(
                    REGEXP_REPLACE(TRIM(v_rows(i).raw_consumption_kwh), '(kwh|wh|w)$', '', 1, 0, 'i')
                );

                IF v_kwh IS NULL THEN
                    ADD_REJECT(v_rows(i), 'FORMAT_ERROR',
                        'Non-numeric consumption reading: "' || v_rows(i).raw_consumption_kwh || '".');
                    CONTINUE;
                END IF;

                IF v_unit_upper IN ('WH', 'W', 'WATTS') OR REGEXP_LIKE(TRIM(v_rows(i).raw_consumption_kwh), '(wh|w)$', 'i') THEN
                    IF REGEXP_LIKE(TRIM(v_rows(i).raw_consumption_kwh), 'kwh$', 'i') THEN
                        v_is_std := TRUE;
                    ELSE
                        -- Standardize Watt-hours to kWh
                        v_kwh := ROUND(v_kwh / 1000, 4);
                        v_is_std := TRUE;
                    END IF;
                ELSIF v_unit_upper NOT IN ('KWH') THEN
                    ADD_REJECT(v_rows(i), 'UNIT_MISMATCH',
                        'Unsupported energy unit "' || v_rows(i).raw_unit_code || '" (expected kWh or Wh).');
                    CONTINUE;
                END IF;

                -- 4) Sensor Bounds & Extreme Outliers
                IF v_kwh < 0 OR v_kwh > v_max_kwh THEN
                    ADD_REJECT(v_rows(i), 'OUTLIER_SPIKE',
                        'Consumption ' || TO_CHAR(v_kwh, 'FM99990.0000') || ' kWh violates sensor bounds [0, ' ||
                        TO_CHAR(v_max_kwh, 'FM99990.000') || '] kWh.');
                    CONTINUE;
                END IF;

                -- Temperature unit standardization (e.g., "77F" -> Celsius) & bounds check
                v_temp_str := TRIM(v_rows(i).raw_temperature_c);
                IF v_temp_str IS NOT NULL AND REGEXP_LIKE(v_temp_str, 'F$', 'i') THEN
                    v_temp_c := TRY_TO_NUMBER(REGEXP_REPLACE(v_temp_str, 'F$', '', 1, 0, 'i'));
                    IF v_temp_c IS NOT NULL THEN
                        v_temp_c := ROUND((v_temp_c - 32) * 5 / 9, 2);
                        v_is_std := TRUE;
                    END IF;
                ELSE
                    v_temp_c := TRY_TO_NUMBER(v_temp_str);
                END IF;

                v_humidity := TRY_TO_NUMBER(v_rows(i).raw_humidity_percent);
                IF (v_temp_c IS NOT NULL AND (v_temp_c < -40 OR v_temp_c > 60))
                   OR (v_humidity IS NOT NULL AND (v_humidity < 0 OR v_humidity > 100)) THEN
                    ADD_REJECT(v_rows(i), 'OUTLIER_ENV',
                        'Environmental sensor outlier: temp_c=' || NVL(TO_CHAR(v_temp_c), 'NULL') ||
                        ', humidity=' || NVL(TO_CHAR(v_humidity), 'NULL') || '.');
                    CONTINUE;
                END IF;

                -- 5) Duplicate Customer-Hour Timestamp Detection (in-batch & in-DB)
                v_dup_key := TO_CHAR(v_meter_id) || '|' || TO_CHAR(v_ts, 'YYYYMMDDHH24MISS');
                IF v_seen_keys.EXISTS(v_dup_key) THEN
                    ADD_REJECT(v_rows(i), 'DUPLICATE_READING',
                        'Duplicate customer-hour timestamp inside staging batch for customer ' || v_cust_num ||
                        ' at ' || TO_CHAR(v_ts, 'YYYY-MM-DD HH24:MI:SS') || '.');
                    CONTINUE;
                END IF;

                SELECT COUNT(*) INTO v_exists_db
                  FROM CONSUMPTION_LOGS
                 WHERE meter_id = v_meter_id
                   AND reading_timestamp = v_ts;

                IF v_exists_db > 0 THEN
                    ADD_REJECT(v_rows(i), 'DUPLICATE_READING',
                        'Duplicate reading already exists in CONSUMPTION_LOGS for meter ' || v_meter_id ||
                        ' at ' || TO_CHAR(v_ts, 'YYYY-MM-DD HH24:MI:SS') || '.');
                    CONTINUE;
                END IF;

                v_seen_keys(v_dup_key) := 1;

                -- Standardize Season & Behavior Category casing
                v_season := INITCAP(NVL(TRIM(v_rows(i).raw_season), 'Spring'));
                IF v_season NOT IN ('Winter', 'Spring', 'Summer', 'Autumn') THEN
                    v_season := CASE
                        WHEN EXTRACT(MONTH FROM v_ts) IN (12, 1, 2) THEN 'Winter'
                        WHEN EXTRACT(MONTH FROM v_ts) IN (3, 4, 5)  THEN 'Spring'
                        WHEN EXTRACT(MONTH FROM v_ts) IN (6, 7, 8)  THEN 'Summer'
                        ELSE 'Autumn'
                    END;
                    v_is_std := TRUE;
                END IF;

                v_behavior := NVL(TRIM(v_rows(i).raw_behavior_category), 'Moderate_Usage');
                IF v_is_std THEN
                    v_standardized := v_standardized + 1;
                END IF;

                -- Append clean record for FORALL bulk insert
                v_log_idx := v_log_idx + 1;
                v_logs(v_log_idx).log_id                    := NULL;
                v_logs(v_log_idx).meter_id                  := v_meter_id;
                v_logs(v_log_idx).household_id              := v_hh_id;
                v_logs(v_log_idx).reading_timestamp         := v_ts;
                v_logs(v_log_idx).reading_hour              := EXTRACT(HOUR FROM v_ts);
                v_logs(v_log_idx).day_of_week               := NVL(TRY_TO_NUMBER(v_rows(i).raw_day_of_week), MOD(TRUNC(v_ts) - TRUNC(v_ts, 'IW'), 7));
                v_logs(v_log_idx).reading_month             := EXTRACT(MONTH FROM v_ts);
                v_logs(v_log_idx).is_weekend                := NVL(TRY_TO_NUMBER(v_rows(i).raw_is_weekend), 0);
                v_logs(v_log_idx).season                    := v_season;
                v_logs(v_log_idx).kwh_consumed              := v_kwh;
                v_logs(v_log_idx).temperature_c             := v_temp_c;
                v_logs(v_log_idx).humidity_percent          := v_humidity;
                v_logs(v_log_idx).is_peak_hour              := NVL(TRY_TO_NUMBER(v_rows(i).raw_peak_hour), 0);
                v_logs(v_log_idx).price_per_kwh             := TRY_TO_NUMBER(v_rows(i).raw_price_per_kwh);
                v_logs(v_log_idx).ac_usage_hours            := LEAST(GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_ac_usage_hours), 0), 0), 1);
                v_logs(v_log_idx).heater_usage_hours        := LEAST(GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_heater_usage_hours), 0), 0), 1);
                v_logs(v_log_idx).washing_machine_usage     := CASE WHEN NVL(TRY_TO_NUMBER(v_rows(i).raw_washing_machine_usage), 0) = 1 THEN 1 ELSE 0 END;
                v_logs(v_log_idx).lighting_usage_hours      := LEAST(GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_lighting_usage_hours), 0), 0), 1);
                v_logs(v_log_idx).cooking_usage_hours       := LEAST(GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_cooking_usage_hours), 0), 0), 1);
                v_logs(v_log_idx).entertainment_usage_hours := LEAST(GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_entertainment_usage_hours), 0), 0), 1);
                v_logs(v_log_idx).ev_charging_kwh           := GREATEST(NVL(TRY_TO_NUMBER(v_rows(i).raw_ev_charging_kwh), 0), 0);
                v_logs(v_log_idx).pricing_influence_score   := TRY_TO_NUMBER(v_rows(i).raw_pricing_influence);
                v_logs(v_log_idx).weather_influence_score   := TRY_TO_NUMBER(v_rows(i).raw_weather_influence);
                v_logs(v_log_idx).appliance_influence_score := TRY_TO_NUMBER(v_rows(i).raw_appliance_influence);
                v_logs(v_log_idx).household_influence_score := TRY_TO_NUMBER(v_rows(i).raw_household_influence);
                v_logs(v_log_idx).prev_hour_kwh             := TRY_TO_NUMBER(v_rows(i).raw_prev_hour_kwh);
                v_logs(v_log_idx).prev_day_same_hour_kwh    := TRY_TO_NUMBER(v_rows(i).raw_prev_day_same_hour_kwh);
                v_logs(v_log_idx).rolling_24h_avg_kwh       := TRY_TO_NUMBER(v_rows(i).raw_rolling_24h_avg_kwh);
                v_logs(v_log_idx).behavior_category         := v_behavior;
                v_logs(v_log_idx).source_record_id          := TRY_TO_NUMBER(v_rows(i).raw_record_id);
                v_logs(v_log_idx).validation_status         := CASE WHEN v_kwh > (v_max_kwh * 0.65) THEN 'FLAGGED_ANOMALY' ELSE 'VALID' END;
                v_logs(v_log_idx).validated_by_user_id      := v_uid;
                v_logs(v_log_idx).created_at                := SYSTIMESTAMP;

                v_upd_idx := v_upd_idx + 1;
                v_upd_stg_ids(v_upd_idx)  := v_rows(i).staging_id;
                v_upd_statuses(v_upd_idx) := 'LOADED';
                v_valid_rows := v_valid_rows + 1;
            END LOOP;

            -- Bulk insert clean records using FORALL SAVE EXCEPTIONS
            IF v_logs.COUNT > 0 THEN
                BEGIN
                    FORALL j IN 1 .. v_logs.COUNT SAVE EXCEPTIONS
                        INSERT INTO CONSUMPTION_LOGS VALUES v_logs(j);
                EXCEPTION
                    WHEN e_forall_dml THEN
                        v_dml_errors := SQL%BULK_EXCEPTIONS.COUNT;
                        v_valid_rows := v_valid_rows - v_dml_errors;
                        v_rejected_rows := v_rejected_rows + v_dml_errors;
                END;
            END IF;

            -- Bulk insert rejection audit rows
            IF v_rejects.COUNT > 0 THEN
                FORALL j IN 1 .. v_rejects.COUNT
                    INSERT INTO ETL_REJECTION_LOG VALUES v_rejects(j);
            END IF;

            -- Bulk update staging status
            IF v_upd_stg_ids.COUNT > 0 THEN
                FORALL j IN 1 .. v_upd_stg_ids.COUNT
                    UPDATE STAGING_RAW_ENERGY
                       SET process_status = v_upd_statuses(j)
                     WHERE staging_id = v_upd_stg_ids(j);
            END IF;
        END LOOP;
        CLOSE c_pending;

        UPDATE ETL_BATCH_SUMMARY
           SET completed_at          = SYSTIMESTAMP,
               total_staged_rows     = v_total_rows,
               valid_inserted_rows   = v_valid_rows,
               standardized_rows     = v_standardized,
               rejected_rows         = v_rejected_rows,
               missing_value_rejects = v_missing_cnt,
               format_error_rejects  = v_format_cnt,
               duplicate_rejects     = v_dup_cnt,
               outlier_rejects       = v_outlier_cnt,
               unit_mismatch_rejects = v_unit_cnt,
               status                = 'COMPLETED',
               summary_notes         = 'Cleaned & loaded ' || v_valid_rows || ' of ' || v_total_rows ||
                                       ' staged rows; standardized ' || v_standardized || ' rows; rejected ' ||
                                       v_rejected_rows || ' invalid rows.'
         WHERE batch_id = p_batch_id;

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            UPDATE ETL_BATCH_SUMMARY
               SET completed_at  = SYSTIMESTAMP,
                   status        = 'FAILED',
                   summary_notes = SUBSTR(SQLERRM, 1, 1000)
             WHERE batch_id = p_batch_id;
            COMMIT;
            RAISE;
    END PROCESS_STAGING_BATCH;

    PROCEDURE PRINT_BATCH_REPORT(p_batch_id IN NUMBER) IS
        v_b ETL_BATCH_SUMMARY%ROWTYPE;
    BEGIN
        SELECT * INTO v_b FROM ETL_BATCH_SUMMARY WHERE batch_id = p_batch_id;
        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('ETL LOAD & REJECTION SUMMARY REPORT (BATCH #' || v_b.batch_id || ')');
        DBMS_OUTPUT.PUT_LINE('Batch Name   : ' || v_b.batch_name);
        DBMS_OUTPUT.PUT_LINE('Source File  : ' || v_b.source_file);
        DBMS_OUTPUT.PUT_LINE('Status       : ' || v_b.status);
        DBMS_OUTPUT.PUT_LINE('Total Staged : ' || v_b.total_staged_rows);
        DBMS_OUTPUT.PUT_LINE('Valid Loaded : ' || v_b.valid_inserted_rows);
        DBMS_OUTPUT.PUT_LINE('Standardized : ' || v_b.standardized_rows || ' (Wh->kWh, F->C, Season)');
        DBMS_OUTPUT.PUT_LINE('Rejected     : ' || v_b.rejected_rows);
        DBMS_OUTPUT.PUT_LINE('  - Missing Values : ' || v_b.missing_value_rejects);
        DBMS_OUTPUT.PUT_LINE('  - Format Errors  : ' || v_b.format_error_rejects);
        DBMS_OUTPUT.PUT_LINE('  - Duplicates     : ' || v_b.duplicate_rejects);
        DBMS_OUTPUT.PUT_LINE('  - Outliers       : ' || v_b.outlier_rejects);
        DBMS_OUTPUT.PUT_LINE('  - Unit Mismatch  : ' || v_b.unit_mismatch_rejects);
        DBMS_OUTPUT.PUT_LINE('============================================================');
    END PRINT_BATCH_REPORT;

END PKG_ENERGY_ETL;
/
