-- Hehe n'ubusinzi Rwanda: initial data validation and loading.
-- Compile using HEHE_RW_PROJECT (F5). This script does not import data.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
CREATE OR REPLACE PACKAGE pkg_rw_loading AS
    PROCEDURE load_survey;
    PROCEDURE load_history;
END pkg_rw_loading;
/
SHOW ERRORS
CREATE OR REPLACE PACKAGE BODY pkg_rw_loading AS
    -- A private exception for records that fail our validation rules.
    e_bad_row EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bad_row, -20101);

    PROCEDURE require_value(p_valid BOOLEAN, p_reason VARCHAR2) IS
    BEGIN
        IF p_valid IS NULL OR NOT p_valid THEN
            RAISE_APPLICATION_ERROR(-20101, p_reason);
        END IF;
    END;

    -- Convert integer text safely; invalid values become NULL.
    FUNCTION whole_number(p_text VARCHAR2) RETURN NUMBER IS
    BEGIN
        IF REGEXP_LIKE(p_text, '^[0-9]{1,18}$') THEN
            RETURN TO_NUMBER(p_text);
        END IF;
        RETURN NULL;
    END;

    -- CSV decimals use a dot regardless of Oracle session language.
    FUNCTION decimal_number(p_text VARCHAR2) RETURN NUMBER IS
    BEGIN
        IF REGEXP_LIKE(p_text, '^[0-9]{1,18}$') THEN
            RETURN TO_NUMBER(p_text);
        ELSIF REGEXP_LIKE(p_text, '^[0-9]{1,18}\.[0-9]{1,18}$') THEN
            RETURN TO_NUMBER(p_text, '999999999999999999D999999999999999999',
                             'NLS_NUMERIC_CHARACTERS=''.,''');
        END IF;
        RETURN NULL;
    END;

    PROCEDURE finish_load(p_load NUMBER, p_loaded NUMBER,
                          p_rejected NUMBER, p_flagged NUMBER) IS
    BEGIN
        UPDATE load_runs SET loaded_rows = p_loaded,
            rejected_rows = p_rejected, flagged_rows = p_flagged,
            status = 'SUCCESS' WHERE load_id = p_load;
        INSERT INTO audit_log (user_id, action, table_name, record_id, new_value)
        SELECT user_id, 'DATA_LOAD', 'LOAD_RUNS', load_id,
               'Loaded=' || loaded_rows || '; Rejected=' || rejected_rows
        FROM load_runs WHERE load_id = p_load;
        DBMS_OUTPUT.PUT_LINE('Loaded: ' || p_loaded ||
            '; Rejected: ' || p_rejected || '; Flagged: ' || p_flagged);
    END;

    PROCEDURE load_survey IS
        CURSOR c_survey IS SELECT * FROM stg_rw_survey;
        TYPE t_batch IS TABLE OF c_survey%ROWTYPE;
        v_batch t_batch;
        v_row c_survey%ROWTYPE;
        v_user NUMBER;
        v_survey NUMBER;
        v_load NUMBER;
        v_total NUMBER;
        v_count NUMBER;
        v_loaded NUMBER := 0;
        v_rejected NUMBER := 0;
        v_flagged NUMBER := 0;
        v_age NUMBER;
        v_weight NUMBER;
        v_province NUMBER;
        v_district NUMBER;
        v_cluster NUMBER;
        v_stratum NUMBER;
        v_frequency NUMBER;
        v_quantity NUMBER;
        v_education VARCHAR2(30);
        v_residence VARCHAR2(10);
        v_status VARCHAR2(25);
        v_note VARCHAR2(250);
        v_id NUMBER;
        v_reason VARCHAR2(1000);
    BEGIN
        pkg_rw_security.check_role('ADMIN');
        v_user := pkg_rw_security.current_user_id;
        -- This is an initial import, not a destructive refresh.
        LOCK TABLE respondents IN EXCLUSIVE MODE;
        SELECT COUNT(*) INTO v_count FROM respondents;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20102, 'Survey already loaded; initial import refused.');
        END IF;
        SELECT survey_id INTO v_survey FROM surveys
        WHERE survey_name = 'Rwanda Demographic and Health Survey' AND survey_year = 2025;
        SELECT COUNT(*) INTO v_total FROM stg_rw_survey;
        INSERT INTO load_runs (user_id, source_name, total_rows)
        VALUES (v_user, 'NISR RDHS 2025', v_total) RETURNING load_id INTO v_load;

        OPEN c_survey;
        LOOP
            -- Read 500 records at a time rather than the entire dataset.
            FETCH c_survey BULK COLLECT INTO v_batch LIMIT 500;
            EXIT WHEN v_batch.COUNT = 0;
            FOR i IN 1 .. v_batch.COUNT LOOP
                v_row := v_batch(i);
                SAVEPOINT survey_row;
                BEGIN
                    v_age := whole_number(v_row.age);
                    v_weight := decimal_number(v_row.survey_weight);
                    v_province := whole_number(v_row.province_id);
                    v_district := whole_number(v_row.district_id);
                    v_cluster := whole_number(v_row.cluster_id);
                    v_stratum := whole_number(v_row.stratum_id);
                    v_frequency := whole_number(v_row.drinking_frequency);
                    v_quantity := whole_number(v_row.drinking_quantity);
                    v_note := NULL;

                    require_value(v_row.gender IN ('F','M'), 'Invalid gender');
                    require_value(REGEXP_LIKE(v_row.source_key, '^[0-9a-f]{64}$'), 'Invalid respondent key');
                    require_value(v_age >= 15 AND ((v_row.gender = 'F' AND v_age <= 49)
                        OR (v_row.gender = 'M' AND v_age <= 59)), 'Invalid age');
                    require_value(v_weight > 0, 'Invalid survey weight');
                    SELECT COUNT(*) INTO v_count FROM districts
                    WHERE district_id = v_district AND province_id = v_province;
                    require_value(v_count = 1, 'Invalid district or province');
                    require_value(v_cluster > 0 AND v_stratum > 0, 'Invalid sampling codes');
                    require_value(v_row.residence_code IN ('1','2'), 'Invalid residence code');
                    require_value(v_row.education_code IN ('0','1','2','3'), 'Invalid education code');
                    require_value(v_frequency BETWEEN 0 AND 31 OR v_frequency IN (95,96),
                                  'Invalid drinking frequency');
                    v_residence := CASE v_row.residence_code WHEN '1' THEN 'URBAN' ELSE 'RURAL' END;
                    v_education := CASE v_row.education_code WHEN '0' THEN 'NONE'
                        WHEN '1' THEN 'PRIMARY' WHEN '2' THEN 'SECONDARY' ELSE 'HIGHER' END;
                    IF v_frequency IN (0,96) THEN
                        require_value(v_row.drinking_quantity IS NULL, 'Unexpected quantity for skipped question');
                        v_status := CASE v_frequency WHEN 96 THEN 'NEVER' ELSE 'FORMER' END;
                    ELSE
                        require_value(v_quantity BETWEEN 0 AND 40, 'Missing or invalid drinking quantity');
                        v_status := 'PAST_MONTH';
                        IF v_quantity = 0 THEN
                            v_note := 'Less than one standard drink';
                        ELSIF v_quantity = 40 THEN
                            v_note := '40 or more drinks (top-coded)';
                        END IF;
                    END IF;

                    INSERT INTO respondents (survey_id, district_id, source_key, gender,
                        age, education_level, residence_type, survey_weight, cluster_id, stratum_id)
                    VALUES (v_survey, v_district, v_row.source_key, v_row.gender,
                        v_age, v_education, v_residence, v_weight, v_cluster, v_stratum)
                    RETURNING respondent_id INTO v_id;
                    INSERT INTO alcohol_responses (respondent_id, drinking_frequency,
                        drinking_quantity, consumption_status, quality_note)
                    VALUES (v_id, v_frequency, v_quantity, v_status, v_note);
                    v_loaded := v_loaded + 1;
                    IF v_note IS NOT NULL THEN v_flagged := v_flagged + 1; END IF;
                EXCEPTION
                    WHEN e_bad_row OR DUP_VAL_ON_INDEX THEN
                        IF SQLCODE = -1 THEN v_reason := 'Duplicate respondent or response';
                        ELSE v_reason := SQLERRM; END IF;
                        ROLLBACK TO survey_row;
                        INSERT INTO rejected_rows (load_id, source_row, rejection_reason)
                        VALUES (v_load, 'gender=' || v_row.gender || '; key=' || v_row.source_key,
                                v_reason);
                        v_rejected := v_rejected + 1;
                END;
            END LOOP;
        END LOOP;
        CLOSE c_survey;
        finish_load(v_load, v_loaded, v_rejected, v_flagged);
        -- Caller commits only after both imports have succeeded.
    END;

    PROCEDURE load_history IS
        v_user NUMBER;
        v_load NUMBER;
        v_total NUMBER;
        v_count NUMBER;
        v_year NUMBER;
        v_value NUMBER;
        v_loaded NUMBER := 0;
        v_rejected NUMBER := 0;
        v_reason VARCHAR2(1000);
    BEGIN
        pkg_rw_security.check_role('ADMIN');
        v_user := pkg_rw_security.current_user_id;
        LOCK TABLE alcohol_history IN EXCLUSIVE MODE;
        SELECT COUNT(*) INTO v_count FROM alcohol_history;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20103, 'History already loaded; initial import refused.');
        END IF;
        SELECT COUNT(*) INTO v_total FROM stg_rw_history;
        INSERT INTO load_runs (user_id, source_name, total_rows)
        VALUES (v_user, 'WHO alcohol history Rwanda', v_total) RETURNING load_id INTO v_load;
        FOR r IN (SELECT * FROM stg_rw_history) LOOP
            BEGIN
                v_year := whole_number(r.observation_year);
                v_value := decimal_number(r.consumption_value);
                require_value(r.country = 'RWA', 'Invalid country');
                require_value(v_year BETWEEN 2000 AND 2024, 'Invalid observation year');
                require_value(v_value >= 0, 'Invalid consumption value');
                INSERT INTO alcohol_history (observation_year, consumption_value, source_url)
                VALUES (v_year, v_value, 'https://ghoapi.azureedge.net/api/SA_0000001688');
                v_loaded := v_loaded + 1;
            EXCEPTION
                WHEN e_bad_row OR DUP_VAL_ON_INDEX THEN
                    IF SQLCODE = -1 THEN v_reason := 'Duplicate observation year';
                    ELSE v_reason := SQLERRM; END IF;
                    INSERT INTO rejected_rows (load_id, source_row, rejection_reason)
                    VALUES (v_load, r.country || ',' || r.observation_year || ',' || r.consumption_value,
                            v_reason);
                    v_rejected := v_rejected + 1;
            END;
        END LOOP;
        finish_load(v_load, v_loaded, v_rejected, 0);
    END;
END pkg_rw_loading;
/
SHOW ERRORS
SELECT object_name, object_type, status FROM user_objects
WHERE object_name = 'PKG_RW_LOADING' ORDER BY object_type;
DECLARE
    v_valid NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_valid FROM user_objects
    WHERE object_name = 'PKG_RW_LOADING' AND status = 'VALID'
      AND object_type IN ('PACKAGE','PACKAGE BODY');
    IF v_valid <> 2 THEN
        RAISE_APPLICATION_ERROR(-20104, 'Loading package compilation failed.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Loading package compiled successfully.');
END;
/
