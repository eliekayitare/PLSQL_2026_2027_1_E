-- Run once as CONFLICT_MONITOR after the initial load and officer setup.
CREATE TABLE staging_load_results (
    staging_id NUMBER PRIMARY KEY REFERENCES ged_staging(staging_id),
    outcome VARCHAR2(10) NOT NULL CHECK (outcome IN ('LOADED','REJECTED')),
    error_code NUMBER,
    error_message VARCHAR2(1000),
    processed_by VARCHAR2(128) NOT NULL,
    processed_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE OR REPLACE PROCEDURE load_new_staging AUTHID DEFINER AS
    CURSOR pending IS
        SELECT s.staging_id FROM ged_staging s
        WHERE NOT EXISTS (SELECT 1 FROM staging_load_results r WHERE r.staging_id = s.staging_id)
        ORDER BY s.staging_id;
    TYPE id_list IS TABLE OF NUMBER;
    TYPE error_map IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_ids id_list;
    l_errors error_map;
    l_code NUMBER;
    l_message VARCHAR2(1000);
    l_loaded NUMBER := 0;
    l_rejected NUMBER := 0;
    bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(bulk_errors, -24381);
BEGIN
    SAVEPOINT incremental_start;
    project_security.require_role('DATA_OFFICER');
    -- Serialize import runs until the caller commits or rolls back.
    LOCK TABLE staging_load_results IN EXCLUSIVE MODE;
    OPEN pending;
    LOOP
        FETCH pending BULK COLLECT INTO l_ids LIMIT 500;
        EXIT WHEN l_ids.COUNT = 0;
        l_errors.DELETE;
        BEGIN
            FORALL i IN 1 .. l_ids.COUNT SAVE EXCEPTIONS
                INSERT INTO incidents (
                    event_id, country_id, event_year, violence_type, conflict_name,
                    side_a, side_b, adm_1, adm_2, location_description, latitude, longitude,
                    date_start, date_end, deaths_civilians, deaths_best, deaths_low, deaths_high, source_article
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
                FROM ged_staging s WHERE s.staging_id = l_ids(i);
        EXCEPTION WHEN bulk_errors THEN
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                l_errors(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX) := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
        END;
        FOR i IN 1 .. l_ids.COUNT LOOP
            IF l_errors.EXISTS(i) THEN
                l_code := l_errors(i);
                l_message := SQLERRM(-l_code);
                IF l_code = 1 THEN
                    l_message := 'Duplicate event ID or unique-key conflict.';
                ELSIF l_code = 2290 THEN
                    SELECT CASE
                        WHEN TO_NUMBER(deaths_civilians DEFAULT NULL ON CONVERSION ERROR) < 0
                          OR TO_NUMBER(deaths_best DEFAULT NULL ON CONVERSION ERROR) < 0
                          OR TO_NUMBER(deaths_low DEFAULT NULL ON CONVERSION ERROR) < 0
                          OR TO_NUMBER(deaths_high DEFAULT NULL ON CONVERSION ERROR) < 0
                        THEN 'Fatality estimates cannot be negative.'
                        ELSE 'A data validation constraint was violated (ORA-02290).'
                    END INTO l_message FROM ged_staging WHERE staging_id = l_ids(i);
                END IF;
                INSERT INTO staging_load_results (staging_id, outcome, error_code, error_message, processed_by)
                VALUES (l_ids(i), 'REJECTED', l_code, l_message, SYS_CONTEXT('USERENV','SESSION_USER'));
                l_rejected := l_rejected + 1;
            ELSE
                INSERT INTO staging_load_results (staging_id, outcome, processed_by)
                VALUES (l_ids(i), 'LOADED', SYS_CONTEXT('USERENV','SESSION_USER'));
                l_loaded := l_loaded + 1;
            END IF;
        END LOOP;
    END LOOP;
    CLOSE pending;
    DBMS_OUTPUT.PUT_LINE('Newly loaded: ' || l_loaded || '; newly rejected: ' || l_rejected);
EXCEPTION WHEN OTHERS THEN
    IF pending%ISOPEN THEN CLOSE pending; END IF;
    ROLLBACK TO incremental_start;
    RAISE;
END;
/
SHOW ERRORS PROCEDURE load_new_staging;
