-- Run as CONFLICT_MONITOR. Create the rejection table once.
CREATE TABLE incident_load_rejections (
    staging_id NUMBER NOT NULL,
    rejected_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    error_code NUMBER NOT NULL,
    error_message VARCHAR2(1000) NOT NULL,
    CONSTRAINT incident_load_rejections_pk PRIMARY KEY (staging_id),
    CONSTRAINT incident_load_rejections_fk FOREIGN KEY (staging_id)
        REFERENCES ged_staging (staging_id)
);

CREATE OR REPLACE PROCEDURE load_incidents AS
    CURSOR c_staging IS SELECT staging_id FROM ged_staging ORDER BY staging_id;
    TYPE staging_batch IS TABLE OF ged_staging.staging_id%TYPE;
    l_rows staging_batch;
    l_existing NUMBER;
    l_loaded NUMBER := 0;
    l_rejected NUMBER := 0;
    l_code NUMBER;
    l_message VARCHAR2(1000);
    TYPE number_list IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_failed_ids number_list;
    l_failed_codes number_list;
    l_failure_count PLS_INTEGER;
    bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(bulk_errors, -24381);
BEGIN
    SAVEPOINT load_start;
    -- Prevent accidental duplicates and confusing repeat load totals.
    SELECT (SELECT COUNT(*) FROM incidents) +
           (SELECT COUNT(*) FROM incident_load_rejections)
    INTO l_existing FROM dual;
    IF l_existing > 0 THEN
        RAISE_APPLICATION_ERROR(-20001, 'Load requires empty incidents and rejection tables.');
    END IF;

    OPEN c_staging;
    LOOP
        FETCH c_staging BULK COLLECT INTO l_rows LIMIT 500;
        EXIT WHEN l_rows.COUNT = 0;
        BEGIN
            FORALL i IN 1 .. l_rows.COUNT SAVE EXCEPTIONS
                INSERT INTO incidents (
                    event_id, country_id, event_year, violence_type, conflict_name,
                    side_a, side_b, adm_1, adm_2, location_description,
                    latitude, longitude, date_start, date_end,
                    deaths_civilians, deaths_best, deaths_low, deaths_high, source_article
                )
                SELECT TO_NUMBER(s.source_event_id),
                    (SELECT c.country_id FROM countries c WHERE c.country_name = s.country),
                    TO_NUMBER(s.event_year), TO_NUMBER(s.violence_type), s.conflict_name,
                    s.side_a, s.side_b, s.adm_1, s.adm_2, s.location_description,
                    TO_NUMBER(s.latitude, '999999999D999999999', 'NLS_NUMERIC_CHARACTERS = ''.,'''),
                    TO_NUMBER(s.longitude, '999999999D999999999', 'NLS_NUMERIC_CHARACTERS = ''.,'''),
                    TO_DATE(SUBSTR(s.date_start, 1, 19), 'FXYYYY-MM-DD HH24:MI:SS'),
                    TO_DATE(SUBSTR(s.date_end, 1, 19), 'FXYYYY-MM-DD HH24:MI:SS'),
                    TO_NUMBER(s.deaths_civilians), TO_NUMBER(s.deaths_best),
                    TO_NUMBER(s.deaths_low), TO_NUMBER(s.deaths_high), s.source_article
                FROM ged_staging s WHERE s.staging_id = l_rows(i);
            l_loaded := l_loaded + SQL%ROWCOUNT;
        EXCEPTION
            WHEN bulk_errors THEN
                l_loaded := l_loaded + SQL%ROWCOUNT;
                l_failure_count := SQL%BULK_EXCEPTIONS.COUNT;
                FOR j IN 1 .. l_failure_count LOOP
                    l_failed_ids(j) := l_rows(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX);
                    l_failed_codes(j) := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
                END LOOP;
                FOR j IN 1 .. l_failure_count LOOP
                    l_code := l_failed_codes(j);
                    l_message := SQLERRM(-l_code);
                    IF l_code = 2290 THEN
                        SELECT CASE
                            WHEN TO_NUMBER(deaths_civilians DEFAULT NULL ON CONVERSION ERROR) < 0
                              OR TO_NUMBER(deaths_best DEFAULT NULL ON CONVERSION ERROR) < 0
                              OR TO_NUMBER(deaths_low DEFAULT NULL ON CONVERSION ERROR) < 0
                              OR TO_NUMBER(deaths_high DEFAULT NULL ON CONVERSION ERROR) < 0
                            THEN 'Fatality estimates cannot be negative.'
                            ELSE 'A data validation constraint was violated (ORA-02290).'
                        END INTO l_message
                        FROM ged_staging WHERE staging_id = l_failed_ids(j);
                    END IF;
                    INSERT INTO incident_load_rejections (staging_id, error_code, error_message)
                    VALUES (l_failed_ids(j), l_code, l_message);
                    l_rejected := l_rejected + 1;
                END LOOP;
        END;
    END LOOP;
    CLOSE c_staging;
    DBMS_OUTPUT.PUT_LINE('Loaded: ' || l_loaded || '; rejected: ' || l_rejected);
    -- Caller decides whether to COMMIT after reviewing the counts.
EXCEPTION
    WHEN OTHERS THEN
        IF c_staging%ISOPEN THEN CLOSE c_staging; END IF;
        ROLLBACK TO load_start;
        RAISE;
END;
/
SHOW ERRORS PROCEDURE load_incidents;

