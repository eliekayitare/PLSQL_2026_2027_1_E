SELECT table_name, column_name, data_type, nullable
FROM user_tab_columns
WHERE table_name IN ('LOAD_BATCHES', 'STAGING_AIR_RAW', 'DATA_REJECTS')
ORDER BY table_name, column_id;


SELECT table_name, column_name, data_type, nullable
FROM user_tab_columns
WHERE table_name IN ('LOAD_BATCHES', 'STAGING_AIR_RAW', 'DATA_REJECTS')
ORDER BY table_name, column_id;



SELECT table_name, column_id, column_name, data_type, nullable
FROM user_tab_columns
WHERE table_name = 'DATA_REJECTS'
   OR (table_name IN ('LOAD_BATCHES', 'STAGING_AIR_RAW') AND column_id <= 9)
ORDER BY table_name, column_id;



-- ============================================================================
-- 04_load_staging_data.sql
-- Project : AirSure Rwanda (PL/SQL)
-- Purpose : Insert a load batch and raw staging air-quality rows
-- ============================================================================

DECLARE
    v_batch_id NUMBER;
BEGIN
    SELECT NVL(MAX(batch_id), 0) + 1
    INTO v_batch_id
    FROM load_batches;

    INSERT INTO load_batches (
        batch_id,
        loaded_by,
        source_name,
        rows_read,
        rows_loaded,
        rows_rejected,
        started_at,
        finished_at
    ) VALUES (
        v_batch_id,
        USER,
        'RWANDA_STATIONS_FEED_BATCH_01',
        6,
        6,
        0,
        SYSDATE - (1/24),
        SYSDATE
    );

    -- 1. Lignes valides (stations et polluants de reference)
    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        1, 'KGL', 'Kigali Central Hub', 'URBAN',
        'ST-KGL-01', 'Kigali Central Hub Station', 'PM25', 'ug/m3',
        '2026-11-26 08:00:00', '24.5', 'MODERATE'
    );

    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        2, 'KGL', 'Nyarugenge Commercial Corridor', 'TRAFFIC',
        'ST-KGL-02', 'Nyarugenge Traffic Station', 'NO2', 'ug/m3',
        '2026-11-26 08:15:00', '41.2', 'MODERATE'
    );

    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        3, 'WST', 'Rubavu Lake Basin', 'LAKE',
        'ST-WST-01', 'Rubavu Lake Station', 'PM10', 'ug/m3',
        '2026-11-26 08:30:00', '18.0', 'GOOD'
    );

    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        4, 'NTH', 'Musanze Highland Valley', 'RURAL',
        'ST-NTH-01', 'Musanze Ridge Station', 'O3', 'ug/m3',
        '2026-11-26 08:45:00', '32.8', 'GOOD'
    );

    -- 2. Lignes anormales / invalides (pour tester la validation et les rejets)
    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        5, 'KGL', 'Kigali Central Hub', 'URBAN',
        'ST-KGL-01', 'Kigali Central Hub Station', 'PM25', 'ug/m3',
        '2026-11-26 09:00:00', '-5.0', 'INVALID'
    );

    INSERT INTO staging_air_raw (
        raw_line_no, region_code, zone_name, zone_type,
        station_code, station_name, pollutant_code, unit_symbol,
        measured_at_str, measured_val_str, air_quality_str
    ) VALUES (
        6, 'KGL', 'Unknown Zone', 'URBAN',
        'ST-UNKNOWN', 'Unknown Station', 'PM25', 'ug/m3',
        '2026-11-26 09:15:00', '9999.9', 'EXTREME'
    );

    COMMIT;
END;
/

-- Verification du chargement
SELECT * FROM load_batches ORDER BY batch_id DESC;
SELECT raw_line_no, station_code, pollutant_code, unit_symbol, measured_at_str, measured_val_str, air_quality_str
FROM staging_air_raw
ORDER BY raw_line_no;