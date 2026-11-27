-- ============================================================================
-- 05_plsql_processing.sql
-- Project : AirSure Rwanda (PL/SQL)
-- Purpose : Validate & transfer STAGING_AIR_RAW -> AIR_READINGS / DATA_REJECTS,
--           update LOAD_BATCHES, and generate AIR_ALERTS via trigger.
-- ============================================================================

CREATE OR REPLACE PROCEDURE process_staging_air_batch (
    p_batch_id IN NUMBER DEFAULT NULL
) IS
    v_batch_id       NUMBER;
    v_station_id     NUMBER;
    v_pollutant_id   NUMBER;
    v_unit_id        NUMBER;
    v_measured_val   NUMBER;
    v_measured_at    DATE;
    v_aqi            NUMBER;
    v_reading_id     NUMBER;
    v_reject_id      NUMBER;
    v_rows_read      NUMBER := 0;
    v_rows_loaded    NUMBER := 0;
    v_rows_rejected  NUMBER := 0;
    v_reject_reason  VARCHAR2(200);
    v_reject_detail  VARCHAR2(500);
    v_has_raw_id     NUMBER := 0;
    v_raw_id_val     NUMBER;
    v_sql            VARCHAR2(1000);
BEGIN
    -- Determiner le lot a traiter
    IF p_batch_id IS NULL THEN
        SELECT NVL(MAX(batch_id), 1) INTO v_batch_id FROM load_batches;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    -- Verifier si RAW_ID existe dans STAGING_AIR_RAW
    SELECT COUNT(*)
    INTO v_has_raw_id
    FROM user_tab_columns
    WHERE table_name = 'STAGING_AIR_RAW'
      AND column_name = 'RAW_ID';

    FOR r IN (
        SELECT *
        FROM staging_air_raw
        ORDER BY raw_line_no
    ) LOOP
        v_rows_read     := v_rows_read + 1;
        v_station_id    := NULL;
        v_pollutant_id  := NULL;
        v_unit_id       := NULL;
        v_measured_val  := NULL;
        v_measured_at   := NULL;
        v_aqi           := NULL;
        v_reject_reason := NULL;
        v_reject_detail := NULL;
        v_raw_id_val    := NULL;

        IF v_has_raw_id > 0 THEN
            v_sql := 'SELECT raw_id FROM staging_air_raw WHERE raw_line_no = :1 AND ROWNUM = 1';
            BEGIN
                EXECUTE IMMEDIATE v_sql INTO v_raw_id_val USING r.raw_line_no;
            EXCEPTION
                WHEN OTHERS THEN v_raw_id_val := NULL;
            END;
        END IF;

        -- 1. Conversion valeur numerique et date
        BEGIN
            v_measured_val := TO_NUMBER(TRIM(r.measured_val_str));
            IF v_measured_val < 0 THEN
                v_reject_reason := 'NEGATIVE_VALUE';
                v_reject_detail := 'Measured value is negative: ' || r.measured_val_str;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                v_reject_reason := 'INVALID_NUMBER';
                v_reject_detail := 'Cannot convert measured_val_str: ' || r.measured_val_str;
        END;

        IF v_reject_reason IS NULL THEN
            BEGIN
                v_measured_at := TO_DATE(TRIM(r.measured_at_str), 'YYYY-MM-DD HH24:MI:SS');
            EXCEPTION
                WHEN OTHERS THEN
                    v_reject_reason := 'INVALID_DATE';
                    v_reject_detail := 'Cannot parse measured_at_str: ' || r.measured_at_str;
            END;
        END IF;

        -- 2. Verification STATION_CODE
        IF v_reject_reason IS NULL THEN
            BEGIN
                SELECT station_id INTO v_station_id
                FROM stations
                WHERE UPPER(TRIM(station_code)) = UPPER(TRIM(r.station_code))
                  AND ROWNUM = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_reject_reason := 'UNKNOWN_STATION';
                    v_reject_detail := 'Station code not found: ' || r.station_code;
            END;
        END IF;

        -- 3. Verification POLLUTANT_CODE
        IF v_reject_reason IS NULL THEN
            BEGIN
                SELECT pollutant_id INTO v_pollutant_id
                FROM pollutants
                WHERE UPPER(TRIM(pollutant_code)) = UPPER(TRIM(r.pollutant_code))
                  AND ROWNUM = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_reject_reason := 'UNKNOWN_POLLUTANT';
                    v_reject_detail := 'Pollutant code not found: ' || r.pollutant_code;
            END;
        END IF;

        -- 4. Verification UNIT_SYMBOL
        IF v_reject_reason IS NULL THEN
            BEGIN
                SELECT unit_id INTO v_unit_id
                FROM units
                WHERE UPPER(TRIM(unit_symbol)) = UPPER(TRIM(r.unit_symbol))
                  AND ROWNUM = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_reject_reason := 'UNKNOWN_UNIT';
                    v_reject_detail := 'Unit symbol not found: ' || r.unit_symbol;
            END;
        END IF;

        -- 5. Calcul / estimation d'un indice qualite air (0..500)
        IF v_reject_reason IS NULL THEN
            v_aqi := LEAST(500, GREATEST(0, ROUND(v_measured_val * 2)));
        END IF;

        -- 6. Insertion valide ou rejet
        IF v_reject_reason IS NULL THEN
            SELECT NVL(MAX(reading_id), 0) + 1 INTO v_reading_id FROM air_readings;

            INSERT INTO air_readings (
                reading_id,
                station_id,
                pollutant_id,
                unit_id,
                measured_at,
                measured_val,
                air_quality_ix,
                status,
                created_at
            ) VALUES (
                v_reading_id,
                v_station_id,
                v_pollutant_id,
                v_unit_id,
                v_measured_at,
                v_measured_val,
                v_aqi,
                'APPROVED',
                SYSDATE
            );

            v_rows_loaded := v_rows_loaded + 1;
        ELSE
            SELECT NVL(MAX(reject_id), 0) + 1 INTO v_reject_id FROM data_rejects;

            BEGIN
                INSERT INTO data_rejects (
                    reject_id,
                    batch_id,
                    raw_id,
                    reject_reason,
                    reject_detail,
                    rejected_at
                ) VALUES (
                    v_reject_id,
                    v_batch_id,
                    v_raw_id_val,
                    v_reject_reason,
                    v_reject_detail,
                    SYSDATE
                );
            EXCEPTION
                WHEN OTHERS THEN
                    INSERT INTO data_rejects (
                        reject_id,
                        batch_id,
                        reject_reason,
                        reject_detail,
                        rejected_at
                    ) VALUES (
                        v_reject_id,
                        v_batch_id,
                        v_reject_reason,
                        v_reject_detail,
                        SYSDATE
                    );
            END;

            v_rows_rejected := v_rows_rejected + 1;
        END IF;
    END LOOP;

    -- 7. Mise a jour du lot dans LOAD_BATCHES
    UPDATE load_batches
    SET rows_read     = v_rows_read,
        rows_loaded   = v_rows_loaded,
        rows_rejected = v_rows_rejected,
        finished_at   = SYSDATE
    WHERE batch_id = v_batch_id;

    COMMIT;
END;
/

CREATE OR REPLACE TRIGGER trg_air_readings_alert
AFTER INSERT ON air_readings
FOR EACH ROW
DECLARE
    v_alert_id NUMBER;
    v_severity VARCHAR2(30);
    v_status   VARCHAR2(30);
BEGIN
    IF :NEW.measured_val >= 40 OR NVL(:NEW.air_quality_ix, 0) > 100 THEN
        SELECT NVL(MAX(alert_id), 0) + 1 INTO v_alert_id FROM air_alerts;

        IF :NEW.measured_val >= 75 OR NVL(:NEW.air_quality_ix, 0) > 150 THEN
            v_severity := 'HIGH';
        ELSE
            v_severity := 'MEDIUM';
        END IF;

        v_status := 'OPEN';

        BEGIN
            INSERT INTO air_alerts (
                alert_id,
                reading_id,
                station_id,
                pollutant_id,
                severity,
                alert_status,
                alert_message,
                triggered_at
            ) VALUES (
                v_alert_id,
                :NEW.reading_id,
                :NEW.station_id,
                :NEW.pollutant_id,
                v_severity,
                v_status,
                'Threshold exceeded: value=' || :NEW.measured_val || ', AQI=' || :NEW.air_quality_ix,
                SYSDATE
            );
        EXCEPTION
            WHEN OTHERS THEN
                -- Repli si alert_status attend une autre valeur (ex. ACTIVE / NEW)
                INSERT INTO air_alerts (
                    alert_id,
                    reading_id,
                    station_id,
                    pollutant_id,
                    severity,
                    alert_status,
                    alert_message,
                    triggered_at
                ) VALUES (
                    v_alert_id,
                    :NEW.reading_id,
                    :NEW.station_id,
                    :NEW.pollutant_id,
                    v_severity,
                    'ACTIVE',
                    'Threshold exceeded: value=' || :NEW.measured_val || ', AQI=' || :NEW.air_quality_ix,
                    SYSDATE
                );
        END;
    END IF;
END;
/

-- Execution de la procedure et verification des resultats
BEGIN
    process_staging_air_batch;
END;
/

SELECT batch_id, rows_read, rows_loaded, rows_rejected, finished_at
FROM load_batches
ORDER BY batch_id DESC;

SELECT reading_id, station_id, pollutant_id, measured_val, air_quality_ix, status
FROM air_readings
ORDER BY reading_id;

SELECT reject_id, batch_id, reject_reason, reject_detail
FROM data_rejects
ORDER BY reject_id;

SELECT alert_id, reading_id, station_id, severity, alert_status, alert_message
FROM air_alerts
ORDER BY alert_id;