-- 1. Resume par lot (LOAD_BATCHES)
SELECT batch_id,
       rows_read,
       rows_loaded,
       rows_rejected,
       ROUND((rows_loaded / NULLIF(rows_read, 0)) * 100, 2) AS load_rate_pct,
       finished_at
FROM load_batches
ORDER BY batch_id DESC;

-- 2. Mesures moyennes et indice AQI max par station et polluant
SELECT s.station_code,
       s.station_name,
       p.pollutant_code,
       COUNT(r.reading_id) AS total_readings,
       ROUND(AVG(r.measured_val), 2) AS avg_measured_val,
       MAX(r.air_quality_ix) AS max_aqi
FROM air_readings r
JOIN stations s ON r.station_id = s.station_id
JOIN pollutants p ON r.pollutant_id = p.pollutant_id
GROUP BY s.station_code, s.station_name, p.pollutant_code
ORDER BY max_aqi DESC NULLS LAST;

-- 3. Repartition des alertes actives par severite
SELECT severity,
       alert_status,
       COUNT(*) AS alert_count
FROM air_alerts
GROUP BY severity, alert_status
ORDER BY alert_count DESC;

-- 4. Motifs de rejet dans DATA_REJECTS
SELECT reject_reason,
       COUNT(*) AS reject_count
FROM data_rejects
GROUP BY reject_reason
ORDER BY reject_count DESC;