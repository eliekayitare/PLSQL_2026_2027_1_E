
CREATE OR REPLACE VIEW v_q1_class_timeline AS
SELECT c.class_id,
       c.class_name,
       MIN(r.minute_no)                                          AS first_minute,
       MAX(r.minute_no)                                          AS last_minute,
       MAX(r.minute_no) - MIN(r.minute_no) + 1                   AS minutes_in_class,
       ROUND((MAX(r.minute_no) - MIN(r.minute_no) + 1) / 60, 1)  AS hours_in_class,
       ROUND(AVG(r.tvc_lab), 2)                                  AS avg_tvc,
       ROUND(AVG(r.temperature_c), 1)                            AS avg_temperature_c,
       COUNT(*)                                                  AS readings
FROM   v_ref_readings r
JOIN   freshness_classes c ON c.class_id = r.class_id
GROUP  BY c.class_id, c.class_name;

CREATE OR REPLACE VIEW v_q2_sensor_correlation AS
SELECT t.sensor_code,
       t.target_gases,
       ROUND(cr.corr_with_tvc, 3)  AS corr_with_tvc,
       ROUND(z.zero_reading_pct, 1) AS zero_reading_pct
FROM   sensor_types t
JOIN  (SELECT sensor_code, CORR(sensor_value, tvc) AS corr_with_tvc
       FROM   v_minute_sensor_long
       GROUP  BY sensor_code) cr ON cr.sensor_code = t.sensor_code
JOIN  (SELECT 'MQ2' AS sensor_code, 100 * (COUNT(*) - COUNT(NULLIF(mq2, 0))) / COUNT(*) AS zero_reading_pct FROM v_ref_readings
       UNION ALL SELECT 'MQ3',   100 * (COUNT(*) - COUNT(NULLIF(mq3, 0)))   / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ4',   100 * (COUNT(*) - COUNT(NULLIF(mq4, 0)))   / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ5',   100 * (COUNT(*) - COUNT(NULLIF(mq5, 0)))   / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ135', 100 * (COUNT(*) - COUNT(NULLIF(mq135, 0))) / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ136', 100 * (COUNT(*) - COUNT(NULLIF(mq136, 0))) / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ137', 100 * (COUNT(*) - COUNT(NULLIF(mq137, 0))) / COUNT(*) FROM v_ref_readings
       UNION ALL SELECT 'MQ138', 100 * (COUNT(*) - COUNT(NULLIF(mq138, 0))) / COUNT(*) FROM v_ref_readings
      ) z ON z.sensor_code = t.sensor_code;

CREATE OR REPLACE VIEW v_q3_class_signature AS
SELECT c.class_id,
       c.class_name,
       l.sensor_code,
       ROUND(AVG(l.sensor_value), 1) AS avg_value,
       MIN(l.sensor_value)           AS min_value,
       MAX(l.sensor_value)           AS max_value
FROM   v_ref_sensor_long l
JOIN   freshness_classes c ON c.class_id = l.class_id
GROUP  BY c.class_id, c.class_name, l.sensor_code;

CREATE OR REPLACE VIEW v_q4_climate_by_class AS
SELECT c.class_id,
       c.class_name,
       ROUND(AVG(r.temperature_c), 1) AS avg_temperature_c,
       MIN(r.temperature_c)           AS min_temperature_c,
       MAX(r.temperature_c)           AS max_temperature_c,
       ROUND(AVG(r.humidity_pct), 1)  AS avg_humidity_pct,
       MIN(r.humidity_pct)            AS min_humidity_pct,
       MAX(r.humidity_pct)            AS max_humidity_pct,
       (SELECT ROUND(CORR(humidity_pct, tvc), 3) FROM v_minute_avg)  AS humidity_corr_with_tvc,
       (SELECT ROUND(CORR(temperature_c, tvc), 3) FROM v_minute_avg) AS temperature_corr_with_tvc
FROM   v_ref_readings r
JOIN   freshness_classes c ON c.class_id = r.class_id
GROUP  BY c.class_id, c.class_name;

CREATE OR REPLACE VIEW v_q5_batches_at_risk AS
SELECT batch_code,
       site_code,
       status,
       class_name,
       last_tvc_est,
       minutes_to_spoil,
       device_serial
FROM   v_batch_status
WHERE  is_reference = 'N'
AND    status NOT IN ('SOLD', 'DISPOSED');

CREATE OR REPLACE VIEW v_q6_alert_summary AS
SELECT alert_type,
       severity,
       COUNT(*)                                     AS total_alerts,
       COUNT(DECODE(status, 'OPEN', 1))             AS still_open,
       COUNT(ack_at)                                AS acknowledged,
       ROUND(AVG((ack_at - created_at) * 1440), 1)  AS avg_minutes_to_ack
FROM   spoilage_alerts
GROUP  BY alert_type, severity;

CREATE OR REPLACE VIEW v_q7_data_quality AS
WITH last_run AS (
    SELECT MAX(load_run_id) AS load_run_id
    FROM   load_runs
    WHERE  status = 'DONE' AND file_name = 'beef_quality_4_classes.csv'
)
SELECT 'READ' AS category, 'ROWS_IN_FILE' AS item, rows_read AS row_count
FROM   load_runs WHERE load_run_id = (SELECT load_run_id FROM last_run)
UNION ALL
SELECT 'LOADED', 'ROWS_LOADED', rows_loaded
FROM   load_runs WHERE load_run_id = (SELECT load_run_id FROM last_run)
UNION ALL
SELECT 'REJECTED', reason_code, COUNT(*)
FROM   load_rejects WHERE load_run_id = (SELECT load_run_id FROM last_run)
GROUP  BY reason_code
UNION ALL
SELECT 'FLAGGED', 'SENSOR_ZERO', rows_zero_flag
FROM   load_runs WHERE load_run_id = (SELECT load_run_id FROM last_run)
UNION ALL
SELECT 'FLAGGED', 'SPIKE', rows_spike_flag
FROM   load_runs WHERE load_run_id = (SELECT load_run_id FROM last_run)
UNION ALL
SELECT 'ZERO_BY_SENSOR', 'MQ4', COUNT(*) FROM v_ref_readings WHERE mq4 = 0
UNION ALL
SELECT 'ZERO_BY_SENSOR', 'MQ135', COUNT(*) FROM v_ref_readings WHERE mq135 = 0
UNION ALL
SELECT 'ZERO_BY_SENSOR', 'MQ138', COUNT(*) FROM v_ref_readings WHERE mq138 = 0;
