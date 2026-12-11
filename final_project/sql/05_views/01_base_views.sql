
CREATE OR REPLACE VIEW v_ref_readings AS
SELECT r.*
FROM   sensor_readings r
JOIN   monitoring_sessions s ON s.session_id = r.session_id
JOIN   beef_batches b        ON b.batch_id   = s.batch_id
WHERE  b.is_reference = 'Y'
AND    r.source = 'LOADED';

CREATE OR REPLACE VIEW v_minute_avg AS
SELECT minute_no,
       COUNT(*)                      AS n_readings,
       ROUND(AVG(temperature_c), 2)  AS temperature_c,
       ROUND(AVG(humidity_pct), 2)   AS humidity_pct,
       AVG(NULLIF(mq2, 0))           AS mq2,
       AVG(NULLIF(mq3, 0))           AS mq3,
       AVG(NULLIF(mq4, 0))           AS mq4,
       AVG(NULLIF(mq5, 0))           AS mq5,
       AVG(NULLIF(mq135, 0))         AS mq135,
       AVG(NULLIF(mq136, 0))         AS mq136,
       AVG(NULLIF(mq137, 0))         AS mq137,
       AVG(NULLIF(mq138, 0))         AS mq138,
       AVG(tvc_lab)                  AS tvc,
       MAX(class_id)                 AS class_id
FROM   v_ref_readings
WHERE  quality_flag <> 'SPIKE'
GROUP  BY minute_no;

CREATE OR REPLACE VIEW v_minute_sensor_long AS
SELECT minute_no, 'MQ2' AS sensor_code, mq2 AS sensor_value, tvc FROM v_minute_avg WHERE mq2 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ3', mq3, tvc FROM v_minute_avg WHERE mq3 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ4', mq4, tvc FROM v_minute_avg WHERE mq4 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ5', mq5, tvc FROM v_minute_avg WHERE mq5 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ135', mq135, tvc FROM v_minute_avg WHERE mq135 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ136', mq136, tvc FROM v_minute_avg WHERE mq136 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ137', mq137, tvc FROM v_minute_avg WHERE mq137 IS NOT NULL
UNION ALL
SELECT minute_no, 'MQ138', mq138, tvc FROM v_minute_avg WHERE mq138 IS NOT NULL;

CREATE OR REPLACE VIEW v_ref_sensor_long AS
SELECT class_id, 'MQ2' AS sensor_code, mq2 AS sensor_value FROM v_ref_readings WHERE mq2 > 0
UNION ALL
SELECT class_id, 'MQ3', mq3 FROM v_ref_readings WHERE mq3 > 0
UNION ALL
SELECT class_id, 'MQ4', mq4 FROM v_ref_readings WHERE mq4 > 0
UNION ALL
SELECT class_id, 'MQ5', mq5 FROM v_ref_readings WHERE mq5 > 0
UNION ALL
SELECT class_id, 'MQ135', mq135 FROM v_ref_readings WHERE mq135 > 0
UNION ALL
SELECT class_id, 'MQ136', mq136 FROM v_ref_readings WHERE mq136 > 0
UNION ALL
SELECT class_id, 'MQ137', mq137 FROM v_ref_readings WHERE mq137 > 0
UNION ALL
SELECT class_id, 'MQ138', mq138 FROM v_ref_readings WHERE mq138 > 0;

CREATE OR REPLACE VIEW v_hourly_profile AS
SELECT CEIL(minute_no / 60)            AS hour_no,
       ROUND(AVG(tvc_lab), 3)          AS avg_tvc,
       MAX(class_id)                   AS class_id,
       ROUND(AVG(temperature_c), 2)    AS avg_temperature_c,
       ROUND(AVG(humidity_pct), 2)     AS avg_humidity_pct,
       ROUND(AVG(NULLIF(mq135, 0)), 1) AS avg_mq135,
       ROUND(AVG(NULLIF(mq136, 0)), 1) AS avg_mq136,
       ROUND(AVG(NULLIF(mq137, 0)), 1) AS avg_mq137,
       ROUND(AVG(NULLIF(mq138, 0)), 1) AS avg_mq138,
       ROUND(AVG(NULLIF(mq4, 0)), 1)   AS avg_mq4,
       COUNT(*)                        AS n_readings
FROM   v_ref_readings
GROUP  BY CEIL(minute_no / 60);

CREATE OR REPLACE VIEW v_batch_status AS
SELECT b.batch_id,
       b.batch_code,
       b.site_id,
       s.site_code,
       s.site_name,
       b.cut_type,
       b.weight_kg,
       b.status,
       b.current_class_id,
       c.class_name,
       b.last_tvc_est,
       b.last_reading_at,
       b.is_reference,
       ms.session_id                               AS open_session_id,
       d.serial_no                                 AS device_serial,
       pkg_predict.minutes_to_spoil(ms.session_id) AS minutes_to_spoil
FROM   beef_batches b
JOIN   sites s                   ON s.site_id = b.site_id
LEFT JOIN freshness_classes c    ON c.class_id = b.current_class_id
LEFT JOIN monitoring_sessions ms ON ms.batch_id = b.batch_id AND ms.status = 'OPEN'
LEFT JOIN sensor_devices d       ON d.device_id = ms.device_id;
