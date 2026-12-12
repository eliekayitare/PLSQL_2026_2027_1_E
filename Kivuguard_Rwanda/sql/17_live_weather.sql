CREATE OR REPLACE PACKAGE pkg_live_weather
AUTHID DEFINER AS

    PROCEDURE generate_alerts(
        p_live_weather_id NUMBER
    );

    PROCEDURE expire_alerts;

END pkg_live_weather;
/

CREATE OR REPLACE PACKAGE BODY pkg_live_weather AS

    PROCEDURE generate_alerts(
        p_live_weather_id NUMBER
    ) IS

        v_weather live_weather%ROWTYPE;
        v_risk VARCHAR2(20);

    BEGIN

        SELECT *
        INTO v_weather
        FROM live_weather
        WHERE live_weather_id = p_live_weather_id;

        IF v_weather.data_status <> 'AVAILABLE'
           OR v_weather.observation_time IS NULL
           OR v_weather.observation_time <
              CAST(SYSTIMESTAMP AT TIME ZONE 'Africa/Kigali'
                   AS TIMESTAMP) - INTERVAL '30' MINUTE
           OR v_weather.observation_time >
              CAST(SYSTIMESTAMP AT TIME ZONE 'Africa/Kigali'
                   AS TIMESTAMP) + INTERVAL '5' MINUTE
        THEN
            RETURN;
        END IF;

        FOR r IN (
            SELECT *
            FROM risk_thresholds
            WHERE status = 'ACTIVE'
        ) LOOP

            v_risk := 'UNKNOWN';

            IF r.metric_name = 'WIND_SPEED_10M' THEN

                v_risk := fn_get_weather_risk(
                    'WIND_SPEED_10M',
                    v_weather.wind_speed_10m,
                    'km/h',
                    NULL
                );

            ELSIF r.metric_name = 'WIND_GUSTS_10M' THEN

                v_risk := fn_get_weather_risk(
                    'WIND_GUSTS_10M',
                    v_weather.wind_gusts_10m,
                    'km/h',
                    NULL
                );

            ELSIF r.metric_name = 'RAIN' THEN

                v_risk := fn_get_weather_risk(
                    'RAIN',
                    v_weather.rain,
                    'mm',
                    v_weather.interval_seconds
                );

            END IF;

            IF v_risk IN ('CAUTION', 'HIGH') THEN

                INSERT INTO safety_alerts (
                    district_id,
                    live_weather_id,
                    threshold_id,
                    alert_type,
                    risk_level,
                    alert_message,
                    recommendation,
                    created_at,
                    expires_at,
                    status
                )
                SELECT
                    v_weather.district_id,
                    p_live_weather_id,
                    r.threshold_id,
                    r.metric_name,
                    v_risk,
                    'DEMO ONLY: Weather threshold exceeded',
                    'Informational result. Consult official weather advisories.',
                    LOCALTIMESTAMP,
                    LOCALTIMESTAMP + INTERVAL '30' MINUTE,
                    'ACTIVE'
                FROM dual
                WHERE NOT EXISTS (
                    SELECT 1
                    FROM safety_alerts
                    WHERE live_weather_id = p_live_weather_id
                      AND threshold_id = r.threshold_id
                );

            END IF;

        END LOOP;

    END generate_alerts;


    PROCEDURE expire_alerts IS
    BEGIN

        UPDATE safety_alerts
        SET status = 'EXPIRED'
        WHERE status = 'ACTIVE'
          AND expires_at <= LOCALTIMESTAMP;

    END expire_alerts;

END pkg_live_weather;
/

CREATE OR REPLACE TRIGGER trg_live_weather_alert
AFTER INSERT ON live_weather
FOR EACH ROW
BEGIN

    -- Alert generation is performed after insertion
    -- by the ingestion service to avoid mutating-table errors.

    IF :NEW.wind_speed_10m < 0
       OR :NEW.wind_gusts_10m < 0
       OR :NEW.rain < 0
       OR :NEW.precipitation < 0
    THEN
        RAISE_APPLICATION_ERROR(
            -20901,
            'Invalid negative weather measurement'
        );
    END IF;

END;
/

CREATE OR REPLACE VIEW vw_current_weather AS
SELECT
    district_name,
    observation_time,
    retrieved_at,
    temperature_2m,
    relative_humidity_2m,
    wind_speed_10m,
    wind_gusts_10m,
    rain,
    interval_seconds,
    CASE
        WHEN observation_time IS NULL
        THEN data_status
        WHEN observation_time <
             CAST(SYSTIMESTAMP AT TIME ZONE 'Africa/Kigali'
                  AS TIMESTAMP) - INTERVAL '30' MINUTE
        THEN 'STALE'
        ELSE data_status
    END AS data_status
FROM (
    SELECT
        d.district_name,
        w.*,
        ROW_NUMBER() OVER (
            PARTITION BY w.district_id
            ORDER BY w.retrieved_at DESC,
                     w.live_weather_id DESC
        ) AS rn
    FROM live_weather w
    JOIN districts d
        ON w.district_id = d.district_id
)
WHERE rn = 1;


CREATE OR REPLACE VIEW vw_active_safety_alerts AS
SELECT
    a.alert_id,
    d.district_name,
    a.alert_type,
    a.risk_level,
    a.alert_message,
    a.recommendation,
    a.created_at,
    a.expires_at,
    a.status
FROM safety_alerts a
JOIN districts d
    ON a.district_id = d.district_id
WHERE a.status = 'ACTIVE'
  AND a.expires_at > LOCALTIMESTAMP;


CREATE OR REPLACE VIEW vw_weather_forecasts AS
SELECT
    d.district_name,
    f.forecast_time,
    f.retrieved_at,
    f.temperature_2m,
    f.rain,
    f.wind_speed_10m,
    f.wind_gusts_10m,
    f.weather_code,
    f.source_name
FROM weather_forecasts f
JOIN districts d
    ON f.district_id = d.district_id;


GRANT SELECT ON vw_current_weather
TO KIVUGUARD_APP;

GRANT SELECT ON vw_active_safety_alerts
TO KIVUGUARD_APP;

GRANT SELECT ON vw_weather_forecasts
TO KIVUGUARD_APP;


BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name => 'JOB_ALERT_EXPIRY',
        job_type => 'PLSQL_BLOCK',
        job_action =>
            'BEGIN pkg_live_weather.expire_alerts; COMMIT; END;',
        start_date => SYSTIMESTAMP,
        repeat_interval => 'FREQ=MINUTELY;INTERVAL=5',
        enabled => TRUE,
        auto_drop => FALSE
    );
END;
/