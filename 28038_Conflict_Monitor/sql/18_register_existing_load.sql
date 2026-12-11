-- Run once as CONFLICT_MONITOR after 17_incremental_loading.sql compiles.
-- This step is for the existing, fully successful initial load only.
DECLARE
    l_staged NUMBER; l_incidents NUMBER; l_matched NUMBER; l_distinct NUMBER;
    l_rejections NUMBER; l_registered NUMBER;
BEGIN
    SELECT COUNT(*), COUNT(DISTINCT source_event_id) INTO l_staged, l_distinct FROM ged_staging;
    SELECT COUNT(*) INTO l_incidents FROM incidents;
    SELECT COUNT(*) INTO l_rejections FROM incident_load_rejections;
    SELECT COUNT(*) INTO l_registered FROM staging_load_results;
    SELECT COUNT(*) INTO l_matched FROM ged_staging s JOIN incidents i
      ON TO_CHAR(i.event_id, 'TM9') = s.source_event_id;
    IF l_registered <> 0 OR l_rejections <> 0 OR l_staged <> l_distinct
       OR l_staged <> l_incidents OR l_staged <> l_matched THEN
        RAISE_APPLICATION_ERROR(-20301, 'Initial load does not match staging; no rows registered.');
    END IF;
    INSERT INTO staging_load_results (staging_id, outcome, processed_by)
    SELECT staging_id, 'LOADED', 'INITIAL_LOAD' FROM ged_staging;
    DBMS_OUTPUT.PUT_LINE('Registered existing loaded staging rows: ' || SQL%ROWCOUNT);
END;
/
