-- =====================================================
-- PROJECT: KIVUGUARD RWANDA
-- FILE: 05_data_cleaning.sql
-- PURPOSE: PL/SQL data validation and cleaning
-- =====================================================

SET SERVEROUTPUT ON;

ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

-- =====================================================
-- 1. PACKAGE SPECIFICATION
-- =====================================================

DECLARE
    n NUMBER;
    PROCEDURE ensure_column(t VARCHAR2, c VARCHAR2, typ VARCHAR2) IS
    BEGIN
        SELECT COUNT(*) INTO n FROM user_tab_columns
        WHERE table_name=t AND column_name=c;
        IF n=0 THEN
            EXECUTE IMMEDIATE 'ALTER TABLE '||t||' ADD ('||c||' '||typ||')';
        END IF;
    END;
BEGIN
    ensure_column('FISH_PRODUCTION','METRIC_NAME','VARCHAR2(100)');
    ensure_column('FISH_PRODUCTION','UNIT','VARCHAR2(30)');
    ensure_column('FISH_PRODUCTION','PERIOD_TYPE','VARCHAR2(30)');
    ensure_column('ENFORCEMENT_STATISTICS','PERIOD_TYPE','VARCHAR2(30)');
END;
/

CREATE OR REPLACE PACKAGE pkg_data_cleaning AS

    PROCEDURE clean_weather(p_load_id IN NUMBER);

    PROCEDURE clean_methane(p_load_id IN NUMBER);

    PROCEDURE clean_enforcement(p_load_id IN NUMBER);

    PROCEDURE clean_fish_production(p_load_id IN NUMBER);

END pkg_data_cleaning;
/

-- =====================================================
-- 2. PACKAGE BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY pkg_data_cleaning AS

    e_missing_value EXCEPTION;
    e_invalid_number EXCEPTION;
    e_invalid_date EXCEPTION;
    e_out_of_range EXCEPTION;
    e_invalid_district EXCEPTION;

    -- Convert raw text into a number

    FUNCTION parse_number(
        p_value VARCHAR2
    ) RETURN NUMBER IS
        v_number NUMBER;
    BEGIN

        IF TRIM(p_value) IS NULL THEN
            RETURN NULL;
        END IF;

        IF NOT REGEXP_LIKE(
            TRIM(p_value),
            '^[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([Ee][+-]?[0-9]+)?$'
        ) THEN
            RAISE e_invalid_number;
        END IF;

        BEGIN
            v_number := TO_NUMBER(TRIM(p_value));
        EXCEPTION
            WHEN VALUE_ERROR OR INVALID_NUMBER THEN
                RAISE e_invalid_number;
        END;

        RETURN v_number;

    END parse_number;


    -- Find district reference

    FUNCTION get_district_id(
        p_name VARCHAR2
    ) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN

        SELECT district_id
        INTO v_id
        FROM districts
        WHERE UPPER(TRIM(district_name)) =
              UPPER(TRIM(p_name));

        RETURN v_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_invalid_district;

    END get_district_id;


    -- Record rejected or duplicate records

    PROCEDURE log_rejection(
        p_load_id NUMBER,
        p_table VARCHAR2,
        p_staging_id NUMBER,
        p_type VARCHAR2,
        p_reason VARCHAR2,
        p_raw_data CLOB
    ) IS
    BEGIN

        INSERT INTO rejected_records (
            load_id,
            source_table,
            staging_id,
            rejection_reason,
            rejection_type,
            raw_data
        )
        VALUES (
            p_load_id,
            p_table,
            p_staging_id,
            p_reason,
            p_type,
            p_raw_data
        );

    END log_rejection;


    -- =================================================
    -- 3. HISTORICAL WEATHER CLEANING
    -- =================================================

    PROCEDURE clean_weather(
        p_load_id IN NUMBER
    ) IS

        CURSOR c_weather IS
            SELECT *
            FROM stg_historical_weather
            WHERE load_id = p_load_id
              AND processing_status = 'PENDING'
            ORDER BY staging_id;

        TYPE t_weather_rows IS TABLE OF
            c_weather%ROWTYPE;

        TYPE t_ids IS TABLE OF NUMBER
            INDEX BY PLS_INTEGER;

        TYPE t_statuses IS TABLE OF VARCHAR2(20)
            INDEX BY PLS_INTEGER;

        v_rows t_weather_rows;
        v_ids t_ids;
        v_statuses t_statuses;

        v_district_id NUMBER;
        v_time TIMESTAMP;

        v_temperature NUMBER;
        v_humidity NUMBER;
        v_rain NUMBER;
        v_wind_speed NUMBER;
        v_wind_direction NUMBER;
        v_wind_gusts NUMBER;
        v_pressure NUMBER;
        v_weather_code NUMBER;
        v_latitude NUMBER;
        v_longitude NUMBER;

        v_exists NUMBER;

        v_total NUMBER := 0;
        v_accepted NUMBER := 0;
        v_rejected NUMBER := 0;
        v_duplicates NUMBER := 0;
        v_pending NUMBER := 0;

        v_error VARCHAR2(2000);
        v_error_type VARCHAR2(30);
        v_raw_data CLOB;

        v_dataset VARCHAR2(150);
        v_load_status VARCHAR2(20);
        v_expected NUMBER;

    BEGIN

        -- Lock the load to prevent concurrent processing.

        SELECT dataset_name, status, total_records
        INTO v_dataset, v_load_status, v_expected
        FROM data_load_log
        WHERE load_id = p_load_id
        FOR UPDATE;

        IF v_dataset <> 'Historical Weather' THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Load ID does not belong to weather data'
            );
        END IF;

        IF v_load_status = 'COMPLETED' THEN
            DBMS_OUTPUT.PUT_LINE(
                'This load has already been completed.'
            );
            ROLLBACK;
            RETURN;
        END IF;

        SELECT COUNT(*)
        INTO v_total
        FROM stg_historical_weather
        WHERE load_id = p_load_id;

        IF v_total = 0 OR v_total <> v_expected THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Staging count does not match load report'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Starting historical weather cleaning'
        );

        OPEN c_weather;

        LOOP

            -- Fetch 1,000 records at a time

            FETCH c_weather
            BULK COLLECT INTO v_rows
            LIMIT 1000;

            EXIT WHEN v_rows.COUNT = 0;

            v_ids.DELETE;
            v_statuses.DELETE;

            FOR i IN 1 .. v_rows.COUNT LOOP

                v_ids(i) := v_rows(i).staging_id;
                v_statuses(i) := 'ACCEPTED';

                v_error := NULL;
                v_error_type := NULL;

                v_raw_data :=
                    'District=' || v_rows(i).district ||
                    '; Time=' || v_rows(i).time ||
                    '; Temperature=' ||
                        v_rows(i).temperature_2m ||
                    '; Humidity=' ||
                        v_rows(i).relative_humidity_2m ||
                    '; Rain=' || v_rows(i).rain ||
                    '; Wind speed=' ||
                        v_rows(i).wind_speed_10m ||
                    '; Wind direction=' ||
                        v_rows(i).wind_direction_10m ||
                    '; Wind gusts=' ||
                        v_rows(i).wind_gusts_10m ||
                    '; Pressure=' ||
                        v_rows(i).surface_pressure ||
                    '; Weather code=' ||
                        v_rows(i).weather_code ||
                    '; Latitude=' || v_rows(i).latitude ||
                    '; Longitude=' || v_rows(i).longitude;

                BEGIN

                    -- Required values

                    IF TRIM(v_rows(i).district) IS NULL
                    OR TRIM(v_rows(i).time) IS NULL
                    OR TRIM(v_rows(i).temperature_2m) IS NULL
                    OR TRIM(v_rows(i).rain) IS NULL
                    OR TRIM(v_rows(i).wind_speed_10m) IS NULL
                    OR TRIM(v_rows(i).wind_gusts_10m) IS NULL
                    THEN
                        RAISE e_missing_value;
                    END IF;


                    -- Validate district

                    v_district_id :=
                        get_district_id(v_rows(i).district);


                    -- Convert timestamp

                    BEGIN

                        v_time := TO_TIMESTAMP(
                            TRIM(v_rows(i).time),
                            'FXYYYY-MM-DD"T"HH24:MI'
                        );

                    EXCEPTION
                        WHEN OTHERS THEN
                            RAISE e_invalid_date;
                    END;


                    -- Convert numerical values

                    v_temperature := parse_number(
                        v_rows(i).temperature_2m
                    );

                    v_humidity := parse_number(
                        v_rows(i).relative_humidity_2m
                    );

                    v_rain := parse_number(
                        v_rows(i).rain
                    );

                    v_wind_speed := parse_number(
                        v_rows(i).wind_speed_10m
                    );

                    v_wind_direction := parse_number(
                        v_rows(i).wind_direction_10m
                    );

                    v_wind_gusts := parse_number(
                        v_rows(i).wind_gusts_10m
                    );

                    v_pressure := parse_number(
                        v_rows(i).surface_pressure
                    );

                    v_weather_code := parse_number(
                        v_rows(i).weather_code
                    );

                    v_latitude := parse_number(
                        v_rows(i).latitude
                    );

                    v_longitude := parse_number(
                        v_rows(i).longitude
                    );


                    -- Validate environmental values

                    IF v_temperature < -90
                    OR v_temperature > 60
                    OR v_humidity < 0
                    OR v_humidity > 100
                    OR v_rain < 0
                    OR v_wind_speed < 0
                    OR v_wind_gusts < 0
                    OR v_wind_direction < 0
                    OR v_wind_direction > 360
                    OR v_pressure <= 0
                    OR v_weather_code < 0
                    OR v_weather_code > 99
                    OR v_weather_code <> TRUNC(v_weather_code)
                    OR v_latitude < -90
                    OR v_latitude > 90
                    OR v_longitude < -180
                    OR v_longitude > 180
                    THEN
                        RAISE e_out_of_range;
                    END IF;


                    -- Check for duplicate weather records

                    SELECT COUNT(*)
                    INTO v_exists
                    FROM historical_weather
                    WHERE district_id = v_district_id
                      AND observation_time = v_time;

                    IF v_exists > 0 THEN

                        v_statuses(i) := 'DUPLICATE';
                        v_error_type := 'DUPLICATE';
                        v_error :=
                            'District and timestamp already exist';

                    ELSE

                        -- Transfer valid record

                        INSERT INTO historical_weather (
                            district_id,
                            observation_time,
                            temperature_2m,
                            relative_humidity_2m,
                            rain,
                            wind_speed_10m,
                            wind_direction_10m,
                            wind_gusts_10m,
                            surface_pressure,
                            weather_code,
                            latitude,
                            longitude,
                            source_name
                        )
                        VALUES (
                            v_district_id,
                            v_time,
                            v_temperature,
                            v_humidity,
                            v_rain,
                            v_wind_speed,
                            v_wind_direction,
                            v_wind_gusts,
                            v_pressure,
                            v_weather_code,
                            v_latitude,
                            v_longitude,
                            'Open-Meteo ERA5'
                        );

                    END IF;


                EXCEPTION

                    WHEN e_missing_value THEN
                        v_error_type := 'MISSING_VALUE';
                        v_error := 'Required weather value missing';

                    WHEN e_invalid_number THEN
                        v_error_type := 'INVALID_NUMBER';
                        v_error := 'Invalid numerical value';

                    WHEN e_invalid_date THEN
                        v_error_type := 'INVALID_DATE';
                        v_error := 'Invalid observation timestamp';

                    WHEN e_invalid_district THEN
                        v_error_type := 'INVALID_DISTRICT';
                        v_error := 'District does not exist';

                    WHEN e_out_of_range THEN
                        v_error_type := 'OUT_OF_RANGE';
                        v_error := 'Invalid environmental value';

                    WHEN OTHERS THEN
                        IF SQLCODE IN (-1438, -12899, -2290) THEN
                            v_error_type := 'OTHER';
                            v_error := SUBSTR(SQLERRM, 1, 2000);
                        ELSE
                            RAISE;
                        END IF;

                END;


                -- Record rejected and duplicate rows

                IF v_error_type IS NOT NULL THEN

                    IF v_error_type <> 'DUPLICATE' THEN
                        v_statuses(i) := 'REJECTED';
                    END IF;

                    log_rejection(
                        p_load_id,
                        'STG_HISTORICAL_WEATHER',
                        v_rows(i).staging_id,
                        v_error_type,
                        v_error,
                        v_raw_data
                    );

                END IF;

            END LOOP;


            -- Bulk update staging statuses

            FORALL i IN 1 .. v_ids.COUNT

                UPDATE stg_historical_weather
                SET processing_status = v_statuses(i)
                WHERE staging_id = v_ids(i);

        END LOOP;

        CLOSE c_weather;


        -- =================================================
        -- 4. CALCULATE FINAL LOADING REPORT
        -- =================================================

        SELECT COUNT(*),
               COUNT(CASE
                   WHEN processing_status = 'ACCEPTED'
                   THEN 1 END),
               COUNT(CASE
                   WHEN processing_status = 'REJECTED'
                   THEN 1 END),
               COUNT(CASE
                   WHEN processing_status = 'DUPLICATE'
                   THEN 1 END),
               COUNT(CASE
                   WHEN processing_status = 'PENDING'
                   THEN 1 END)
        INTO v_total,
             v_accepted,
             v_rejected,
             v_duplicates,
             v_pending
        FROM stg_historical_weather
        WHERE load_id = p_load_id;

        IF v_pending <> 0 OR
           v_total <> v_accepted + v_rejected + v_duplicates
        THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Data reconciliation failed'
            );
        END IF;


        UPDATE data_load_log
        SET total_records = v_total,
            accepted_records = v_accepted,
            rejected_records = v_rejected,
            duplicate_records = v_duplicates,
            completed_at = SYSTIMESTAMP,
            status = 'COMPLETED',
            error_message = NULL
        WHERE load_id = p_load_id;

        COMMIT;


        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );

        DBMS_OUTPUT.PUT_LINE('WEATHER CLEANING REPORT');

        DBMS_OUTPUT.PUT_LINE(
            'Total records: ' || v_total
        );

        DBMS_OUTPUT.PUT_LINE(
            'Accepted: ' || v_accepted
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected: ' || v_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Duplicates: ' || v_duplicates
        );

        DBMS_OUTPUT.PUT_LINE(
            'Status: COMPLETED'
        );

        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );


    EXCEPTION

        WHEN OTHERS THEN

            v_error := SUBSTR(SQLERRM, 1, 2000);

            IF c_weather%ISOPEN THEN
                CLOSE c_weather;
            END IF;

            ROLLBACK;

            DBMS_OUTPUT.PUT_LINE(
                'Cleaning failed: ' || v_error
            );

            RAISE;

    END clean_weather;

    FUNCTION optional_date(p VARCHAR2) RETURN DATE IS
    BEGIN
        IF TRIM(p) IS NULL THEN RETURN NULL; END IF;
        RETURN TO_DATE(TRIM(p),'FXYYYY-MM-DD');
    EXCEPTION WHEN OTHERS THEN RAISE e_invalid_date;
    END;

    FUNCTION note_field(p VARCHAR2, k VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(REGEXP_SUBSTR(p, k || ': ([^;]+)',1,1,NULL,1));
    END;


    PROCEDURE clean_methane(p_load_id IN NUMBER) IS
        CURSOR c IS SELECT * FROM stg_methane WHERE load_id=p_load_id AND processing_status='PENDING' ORDER BY staging_id;
        v_dataset VARCHAR2(150); v_status VARCHAR2(20); v_expected NUMBER;
        v_total NUMBER; v_accepted NUMBER; v_rejected NUMBER; v_duplicates NUMBER;
        v_exists NUMBER; v_result VARCHAR2(20); v_reason VARCHAR2(2000);
        v_depth NUMBER; v_p NUMBER; v_c NUMBER; v_pct NUMBER;
        v_value NUMBER; v_page NUMBER; v_district NUMBER; v_species NUMBER;
        v_start DATE; v_end DATE; v_period VARCHAR2(4000); v_metric VARCHAR2(4000); v_unit VARCHAR2(4000);
    BEGIN
        SELECT dataset_name,status,total_records INTO v_dataset,v_status,v_expected FROM data_load_log WHERE load_id=p_load_id FOR UPDATE;
        IF v_dataset <> 'Methane Measurements' THEN RAISE_APPLICATION_ERROR(-20001,'Wrong dataset for load'); END IF;
        IF v_status='COMPLETED' THEN ROLLBACK; DBMS_OUTPUT.PUT_LINE('Already completed'); RETURN; END IF;
        IF v_status <> 'RUNNING' THEN RAISE_APPLICATION_ERROR(-20002,'Load is not ready'); END IF;
        SELECT COUNT(*) INTO v_total FROM stg_methane WHERE load_id=p_load_id;
        IF v_total=0 OR v_total<>v_expected THEN RAISE_APPLICATION_ERROR(-20003,'Staging count mismatch'); END IF;
        FOR r IN c LOOP
            v_result := 'ACCEPTED'; v_reason := NULL;
            BEGIN
                v_depth := parse_number(r.depth_m);
                v_p := parse_number(r.pch4_mbar);
                v_c := parse_number(r.ch4_mmol_l);
                v_pct := parse_number(r.ch4_percentage);
                v_start := optional_date(r.measurement_date);
                IF v_depth IS NULL OR TRIM(r.source_name) IS NULL THEN RAISE e_missing_value; END IF;
                IF v_depth <= 0 OR v_p < 0 OR v_c < 0 OR v_pct < 0 OR v_pct > 100 THEN RAISE e_out_of_range; END IF;

                SELECT COUNT(*) INTO v_exists FROM methane_readings WHERE
                    DECODE(depth_m, v_depth, 1, 0)=1 AND
                    DECODE(measurement_date, v_start, 1, 0)=1 AND
                    DECODE(source_name, r.source_name, 1, 0)=1 AND
                    DECODE(source_url, r.source_url, 1, 0)=1 AND
                    DECODE(pch4_mbar, v_p, 1, 0)=1 AND
                    DECODE(ch4_mmol_l, v_c, 1, 0)=1 AND
                    DECODE(ch4_percentage, v_pct, 1, 0)=1;
                IF v_exists>0 THEN
                    v_result := 'DUPLICATE'; v_reason := 'Matching source record already exists';
                ELSE
                    INSERT INTO methane_readings (depth_m, pch4_mbar, ch4_mmol_l, ch4_percentage, measurement_date, source_name, source_url, notes)
                    VALUES (v_depth, v_p, v_c, v_pct, v_start, r.source_name, r.source_url, r.notes);
                END IF;
            EXCEPTION
                WHEN e_missing_value THEN v_reason := 'Required value missing';
                WHEN e_invalid_number THEN v_reason := 'Invalid numeric value';
                WHEN e_invalid_date THEN v_reason := 'Invalid date';
                WHEN e_invalid_district THEN v_reason := 'Unknown district';
                WHEN e_out_of_range THEN v_reason := 'Value outside permitted range';
                WHEN NO_DATA_FOUND THEN v_reason := 'Unknown reference';
                WHEN OTHERS THEN
                    IF SQLCODE IN (-1438,-12899,-2290,-6502) THEN v_reason := SUBSTR(SQLERRM,1,2000); ELSE RAISE; END IF;
            END;
            IF v_reason IS NOT NULL THEN
                IF v_result <> 'DUPLICATE' THEN v_result := 'REJECTED'; END IF;
                log_rejection(p_load_id,'STG_METHANE',r.staging_id,CASE WHEN v_result='DUPLICATE' THEN 'DUPLICATE' ELSE 'OTHER' END,v_reason,'Original row retained in staging; ID='||r.staging_id);
            END IF;
            UPDATE stg_methane SET processing_status=v_result WHERE staging_id=r.staging_id;
        END LOOP;
        SELECT COUNT(*),COUNT(CASE WHEN processing_status='ACCEPTED' THEN 1 END),COUNT(CASE WHEN processing_status='REJECTED' THEN 1 END),COUNT(CASE WHEN processing_status='DUPLICATE' THEN 1 END)
        INTO v_total,v_accepted,v_rejected,v_duplicates FROM stg_methane WHERE load_id=p_load_id;
        IF v_total<>v_accepted+v_rejected+v_duplicates THEN RAISE_APPLICATION_ERROR(-20004,'Reconciliation failed'); END IF;
        UPDATE data_load_log SET accepted_records=v_accepted,rejected_records=v_rejected,duplicate_records=v_duplicates,status='COMPLETED',completed_at=SYSTIMESTAMP,error_message=NULL WHERE load_id=p_load_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Methane Measurements: total='||v_total||', accepted='||v_accepted||', rejected='||v_rejected||', duplicates='||v_duplicates);
    EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
    END clean_methane;

    PROCEDURE clean_enforcement(p_load_id IN NUMBER) IS
        CURSOR c IS SELECT * FROM stg_enforcement_statistics WHERE load_id=p_load_id AND processing_status='PENDING' ORDER BY staging_id;
        v_dataset VARCHAR2(150); v_status VARCHAR2(20); v_expected NUMBER;
        v_total NUMBER; v_accepted NUMBER; v_rejected NUMBER; v_duplicates NUMBER;
        v_exists NUMBER; v_result VARCHAR2(20); v_reason VARCHAR2(2000);
        v_depth NUMBER; v_p NUMBER; v_c NUMBER; v_pct NUMBER;
        v_value NUMBER; v_page NUMBER; v_district NUMBER; v_species NUMBER;
        v_start DATE; v_end DATE; v_period VARCHAR2(4000); v_metric VARCHAR2(4000); v_unit VARCHAR2(4000);
    BEGIN
        SELECT dataset_name,status,total_records INTO v_dataset,v_status,v_expected FROM data_load_log WHERE load_id=p_load_id FOR UPDATE;
        IF v_dataset <> 'Illegal Fishing Statistics' THEN RAISE_APPLICATION_ERROR(-20001,'Wrong dataset for load'); END IF;
        IF v_status='COMPLETED' THEN ROLLBACK; DBMS_OUTPUT.PUT_LINE('Already completed'); RETURN; END IF;
        IF v_status <> 'RUNNING' THEN RAISE_APPLICATION_ERROR(-20002,'Load is not ready'); END IF;
        SELECT COUNT(*) INTO v_total FROM stg_enforcement_statistics WHERE load_id=p_load_id;
        IF v_total=0 OR v_total<>v_expected THEN RAISE_APPLICATION_ERROR(-20003,'Staging count mismatch'); END IF;
        FOR r IN c LOOP
            v_result := 'ACCEPTED'; v_reason := NULL;
            BEGIN
                v_value := parse_number(r.metric_value);
                v_page := parse_number(r.source_page);
                v_start := optional_date(r.period_start);
                v_end := optional_date(r.period_end);
                v_period := note_field(r.notes,'Period type');
                IF TRIM(r.district_name) IS NOT NULL THEN
                    v_district := get_district_id(r.district_name);
                ELSE v_district := NULL; END IF;
                IF v_value IS NULL OR TRIM(r.geographic_scope) IS NULL OR TRIM(r.period_label) IS NULL OR TRIM(r.source_name) IS NULL OR TRIM(r.value_qualifier) IS NULL OR v_period IS NULL THEN RAISE e_missing_value; END IF;
                IF v_value < 0 OR v_page < 1 OR v_page <> TRUNC(v_page) OR v_start > v_end OR r.value_qualifier NOT IN ('EXACT','AT_LEAST','MORE_THAN','LESS_THAN','APPROXIMATE') THEN RAISE e_out_of_range; END IF;
                IF TRIM(r.metric_name) IS NULL OR TRIM(r.unit) IS NULL THEN RAISE e_missing_value; END IF;

                SELECT COUNT(*) INTO v_exists FROM enforcement_statistics WHERE
                    DECODE(district_id, v_district, 1, 0)=1 AND
                    DECODE(geographic_scope, r.geographic_scope, 1, 0)=1 AND
                    DECODE(period_label, r.period_label, 1, 0)=1 AND
                    DECODE(period_type, v_period, 1, 0)=1 AND
                    DECODE(source_name, r.source_name, 1, 0)=1 AND
                    DECODE(source_url, r.source_url, 1, 0)=1 AND
                    DECODE(metric_value, v_value, 1, 0)=1 AND
                    DECODE(value_qualifier, r.value_qualifier, 1, 0)=1 AND
                    DECODE(metric_name, r.metric_name, 1, 0)=1 AND
                    DECODE(unit, r.unit, 1, 0)=1;
                IF v_exists>0 THEN
                    v_result := 'DUPLICATE'; v_reason := 'Matching source record already exists';
                ELSE
                    INSERT INTO enforcement_statistics (district_id, geographic_scope, period_label, period_start, period_end, metric_value, value_qualifier, source_name, source_url, source_page, notes, period_type, metric_name, unit)
                    VALUES (v_district, r.geographic_scope, r.period_label, v_start, v_end, v_value, r.value_qualifier, r.source_name, r.source_url, v_page, r.notes, v_period, r.metric_name, r.unit);
                END IF;
            EXCEPTION
                WHEN e_missing_value THEN v_reason := 'Required value missing';
                WHEN e_invalid_number THEN v_reason := 'Invalid numeric value';
                WHEN e_invalid_date THEN v_reason := 'Invalid date';
                WHEN e_invalid_district THEN v_reason := 'Unknown district';
                WHEN e_out_of_range THEN v_reason := 'Value outside permitted range';
                WHEN NO_DATA_FOUND THEN v_reason := 'Unknown reference';
                WHEN OTHERS THEN
                    IF SQLCODE IN (-1438,-12899,-2290,-6502) THEN v_reason := SUBSTR(SQLERRM,1,2000); ELSE RAISE; END IF;
            END;
            IF v_reason IS NOT NULL THEN
                IF v_result <> 'DUPLICATE' THEN v_result := 'REJECTED'; END IF;
                log_rejection(p_load_id,'STG_ENFORCEMENT_STATISTICS',r.staging_id,CASE WHEN v_result='DUPLICATE' THEN 'DUPLICATE' ELSE 'OTHER' END,v_reason,'Original row retained in staging; ID='||r.staging_id);
            END IF;
            UPDATE stg_enforcement_statistics SET processing_status=v_result WHERE staging_id=r.staging_id;
        END LOOP;
        SELECT COUNT(*),COUNT(CASE WHEN processing_status='ACCEPTED' THEN 1 END),COUNT(CASE WHEN processing_status='REJECTED' THEN 1 END),COUNT(CASE WHEN processing_status='DUPLICATE' THEN 1 END)
        INTO v_total,v_accepted,v_rejected,v_duplicates FROM stg_enforcement_statistics WHERE load_id=p_load_id;
        IF v_total<>v_accepted+v_rejected+v_duplicates THEN RAISE_APPLICATION_ERROR(-20004,'Reconciliation failed'); END IF;
        UPDATE data_load_log SET accepted_records=v_accepted,rejected_records=v_rejected,duplicate_records=v_duplicates,status='COMPLETED',completed_at=SYSTIMESTAMP,error_message=NULL WHERE load_id=p_load_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Illegal Fishing Statistics: total='||v_total||', accepted='||v_accepted||', rejected='||v_rejected||', duplicates='||v_duplicates);
    EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
    END clean_enforcement;

    PROCEDURE clean_fish_production(p_load_id IN NUMBER) IS
        CURSOR c IS SELECT * FROM stg_fish_production WHERE load_id=p_load_id AND processing_status='PENDING' ORDER BY staging_id;
        v_dataset VARCHAR2(150); v_status VARCHAR2(20); v_expected NUMBER;
        v_total NUMBER; v_accepted NUMBER; v_rejected NUMBER; v_duplicates NUMBER;
        v_exists NUMBER; v_result VARCHAR2(20); v_reason VARCHAR2(2000);
        v_depth NUMBER; v_p NUMBER; v_c NUMBER; v_pct NUMBER;
        v_value NUMBER; v_page NUMBER; v_district NUMBER; v_species NUMBER;
        v_start DATE; v_end DATE; v_period VARCHAR2(4000); v_metric VARCHAR2(4000); v_unit VARCHAR2(4000);
    BEGIN
        SELECT dataset_name,status,total_records INTO v_dataset,v_status,v_expected FROM data_load_log WHERE load_id=p_load_id FOR UPDATE;
        IF v_dataset <> 'Fish Production' THEN RAISE_APPLICATION_ERROR(-20001,'Wrong dataset for load'); END IF;
        IF v_status='COMPLETED' THEN ROLLBACK; DBMS_OUTPUT.PUT_LINE('Already completed'); RETURN; END IF;
        IF v_status <> 'RUNNING' THEN RAISE_APPLICATION_ERROR(-20002,'Load is not ready'); END IF;
        SELECT COUNT(*) INTO v_total FROM stg_fish_production WHERE load_id=p_load_id;
        IF v_total=0 OR v_total<>v_expected THEN RAISE_APPLICATION_ERROR(-20003,'Staging count mismatch'); END IF;
        FOR r IN c LOOP
            v_result := 'ACCEPTED'; v_reason := NULL;
            BEGIN
                v_value := parse_number(r.production_tonnes);
                v_page := parse_number(r.source_page);
                v_start := optional_date(r.period_start);
                v_end := optional_date(r.period_end);
                v_period := note_field(r.notes,'Period type');
                IF TRIM(r.district_name) IS NOT NULL THEN
                    v_district := get_district_id(r.district_name);
                ELSE v_district := NULL; END IF;
                IF v_value IS NULL OR TRIM(r.geographic_scope) IS NULL OR TRIM(r.period_label) IS NULL OR TRIM(r.source_name) IS NULL OR TRIM(r.value_qualifier) IS NULL OR v_period IS NULL THEN RAISE e_missing_value; END IF;
                IF v_value < 0 OR v_page < 1 OR v_page <> TRUNC(v_page) OR v_start > v_end OR r.value_qualifier NOT IN ('EXACT','AT_LEAST','MORE_THAN','LESS_THAN','APPROXIMATE') THEN RAISE e_out_of_range; END IF;
                v_metric := note_field(r.notes,'Original metric');
                v_unit := note_field(r.notes,'Original unit');
                IF v_metric IS NULL OR v_unit IS NULL THEN RAISE e_missing_value; END IF;
                v_species := NULL;
                IF TRIM(r.species_name) IS NOT NULL THEN
                    SELECT species_id INTO v_species FROM fish_species WHERE UPPER(TRIM(common_name))=UPPER(TRIM(r.species_name));
                END IF;

                SELECT COUNT(*) INTO v_exists FROM fish_production WHERE
                    DECODE(district_id, v_district, 1, 0)=1 AND
                    DECODE(geographic_scope, r.geographic_scope, 1, 0)=1 AND
                    DECODE(period_label, r.period_label, 1, 0)=1 AND
                    DECODE(period_type, v_period, 1, 0)=1 AND
                    DECODE(source_name, r.source_name, 1, 0)=1 AND
                    DECODE(source_url, r.source_url, 1, 0)=1 AND
                    DECODE(production_tonnes, v_value, 1, 0)=1 AND
                    DECODE(value_qualifier, r.value_qualifier, 1, 0)=1 AND
                    DECODE(metric_name, v_metric, 1, 0)=1 AND
                    DECODE(unit, v_unit, 1, 0)=1 AND
                    DECODE(species_id, v_species, 1, 0)=1;
                IF v_exists>0 THEN
                    v_result := 'DUPLICATE'; v_reason := 'Matching source record already exists';
                ELSE
                    INSERT INTO fish_production (district_id, geographic_scope, period_label, period_start, period_end, production_tonnes, value_qualifier, source_name, source_url, source_page, notes, period_type, species_id, metric_name, unit)
                    VALUES (v_district, r.geographic_scope, r.period_label, v_start, v_end, v_value, r.value_qualifier, r.source_name, r.source_url, v_page, r.notes, v_period, v_species, v_metric, v_unit);
                END IF;
            EXCEPTION
                WHEN e_missing_value THEN v_reason := 'Required value missing';
                WHEN e_invalid_number THEN v_reason := 'Invalid numeric value';
                WHEN e_invalid_date THEN v_reason := 'Invalid date';
                WHEN e_invalid_district THEN v_reason := 'Unknown district';
                WHEN e_out_of_range THEN v_reason := 'Value outside permitted range';
                WHEN NO_DATA_FOUND THEN v_reason := 'Unknown reference';
                WHEN OTHERS THEN
                    IF SQLCODE IN (-1438,-12899,-2290,-6502) THEN v_reason := SUBSTR(SQLERRM,1,2000); ELSE RAISE; END IF;
            END;
            IF v_reason IS NOT NULL THEN
                IF v_result <> 'DUPLICATE' THEN v_result := 'REJECTED'; END IF;
                log_rejection(p_load_id,'STG_FISH_PRODUCTION',r.staging_id,CASE WHEN v_result='DUPLICATE' THEN 'DUPLICATE' ELSE 'OTHER' END,v_reason,'Original row retained in staging; ID='||r.staging_id);
            END IF;
            UPDATE stg_fish_production SET processing_status=v_result WHERE staging_id=r.staging_id;
        END LOOP;
        SELECT COUNT(*),COUNT(CASE WHEN processing_status='ACCEPTED' THEN 1 END),COUNT(CASE WHEN processing_status='REJECTED' THEN 1 END),COUNT(CASE WHEN processing_status='DUPLICATE' THEN 1 END)
        INTO v_total,v_accepted,v_rejected,v_duplicates FROM stg_fish_production WHERE load_id=p_load_id;
        IF v_total<>v_accepted+v_rejected+v_duplicates THEN RAISE_APPLICATION_ERROR(-20004,'Reconciliation failed'); END IF;
        UPDATE data_load_log SET accepted_records=v_accepted,rejected_records=v_rejected,duplicate_records=v_duplicates,status='COMPLETED',completed_at=SYSTIMESTAMP,error_message=NULL WHERE load_id=p_load_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Fish Production: total='||v_total||', accepted='||v_accepted||', rejected='||v_rejected||', duplicates='||v_duplicates);
    EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
    END clean_fish_production;

END pkg_data_cleaning;
/
SHOW ERRORS PACKAGE pkg_data_cleaning;
SHOW ERRORS PACKAGE BODY pkg_data_cleaning;

SET SERVEROUTPUT ON;

ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

BEGIN
    pkg_data_cleaning.clean_methane(2);
    pkg_data_cleaning.clean_enforcement(3);
    pkg_data_cleaning.clean_fish_production(4);
END;
/

SELECT load_id,
       dataset_name,
       total_records,
       accepted_records,
       rejected_records,
       duplicate_records,
       status
FROM data_load_log
ORDER BY load_id;