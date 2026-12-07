SET DEFINE OFF
-- =====================================================================
-- File    : 05_etl_pkg.sql
-- Purpose : Move NISR data from STG_NISR_RAW (raw text, one row per Excel
--           cell) into the clean tables, using BULK COLLECT + FORALL.
--           Bad rows are never lost: they go to ETL_REJECTED_RECORDS with
--           a category and a reason.
--
-- Data problems found in the 5 NISR workbooks and the decision taken:
--   AGGREGATE_ROW      'Total', 'S/Total', 'National', 'SSF', 'LSF', '2024A',
--                      'Change' rows are totals / comparisons, not districts
--                      -> rejected (would double-count production)
--   CATEGORY_SUBTOTAL  'Cereals', 'Tubers and Roots', 'Bananas', 'Bean',
--                      'Legumes and Pulses' ... columns are sums of other
--                      columns -> rejected (would double-count)
--   TABLE_VARIANT      'large scale farmers' / 'SITE' yield tables repeat the
--                      district tables for a sub-group -> rejected
--   MISSING_VALUE      empty cell or '-'  -> rejected
--   NON_NUMERIC        text where a number is expected -> rejected
--   NEGATIVE_VALUE     negative area / production / yield -> rejected
--   OUT_OF_RANGE       percentage outside 0-100 -> rejected
--   OUTLIER            yield above the crop's maximum plausible yield
--                      (CROPS.max_yield_kg_ha) -> rejected
--   UNKNOWN_DISTRICT / UNMAPPED_CROP / UNKNOWN_COLUMN  label not recognised
--   DUPLICATE          same season + district + crop + metric already seen
--                      in this run (the same table appears twice in a file)
--   NO_SEASON          year / season cannot be read from the table title
--   Different spellings ('Beans','Bean ','Soya beans','Soybean',...) are
--   mapped through CROP_ALIASES; district names are trimmed and upper-cased.
--   Units: production MT, area Ha, yield Kg/Ha are kept in their NISR units
--   (one unit per column, written in the column name).
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_etl_pkg AS
    e_nothing_staged EXCEPTION;  PRAGMA EXCEPTION_INIT(e_nothing_staged, -20030);
    e_run_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_run_not_found,  -20031);

    c_batch_size CONSTANT PLS_INTEGER := 2000;

    -- main load: returns the run id
    PROCEDURE run_load(p_user_id IN NUMBER, p_run_id OUT NUMBER);
    -- puts all staged rows back to NEW so the load can be repeated
    PROCEDURE restage(p_user_id IN NUMBER);
    -- prints what was loaded and rejected (DBMS_OUTPUT)
    PROCEDURE print_load_report(p_user_id IN NUMBER, p_run_id IN NUMBER DEFAULT NULL);
    -- pure functions (also used in tests)
    FUNCTION metric_of(p_title IN VARCHAR2) RETURN VARCHAR2;
    FUNCTION safe_number(p_raw IN VARCHAR2) RETURN NUMBER;
END agri_etl_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_etl_pkg AS

    -- lookup caches (filled once per run with cursors)
    TYPE t_map IS TABLE OF NUMBER INDEX BY VARCHAR2(100);
    g_district t_map;
    g_crop     t_map;
    g_maxyield t_map;     -- key = crop_id
    g_season   t_map;     -- key = year||code
    g_seen     t_map;     -- duplicate detector

    -- ------------------------------------------------------------ helpers
    FUNCTION norm(p IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN UPPER(TRIM(REGEXP_REPLACE(p, '\s+', ' ')));
    END norm;

    FUNCTION safe_number(p_raw IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(TRIM(p_raw) DEFAULT NULL ON CONVERSION ERROR);
    END safe_number;

    FUNCTION metric_of(p_title IN VARCHAR2) RETURN VARCHAR2 IS
        t VARCHAR2(400) := UPPER(p_title);
    BEGIN
        IF t LIKE '%LARGE SCALE%' OR t LIKE '%LARGE-SCALE%' OR t LIKE '%SITE%' THEN RETURN 'VARIANT';
        ELSIF t LIKE '%USE OF%PRODUCTION%'        THEN RETURN 'USE';   -- before 'CROP PRODUCTION BY'
        ELSIF t LIKE '%CROP PRODUCTION BY%'       THEN RETURN 'PRODUCTION';
        ELSIF t LIKE '%CULTIVATED AREA BY CROP%'  THEN RETURN 'CULT_AREA';
        ELSIF t LIKE '%HARVESTED AREA BY CROP%'   THEN RETURN 'HARV_AREA';
        ELSIF t LIKE '%AVERAGE YIELD%'            THEN RETURN 'YIELD';
        ELSIF t LIKE '%USE OF INORGANIC FERTILI%' THEN RETURN 'FERT_INORGANIC';
        ELSIF t LIKE '%USE OF ORGANIC FERTILI%'   THEN RETURN 'FERT_ORGANIC';
        ELSIF t LIKE '%USE OF%PRODUCTION%'        THEN RETURN 'USE';
        END IF;
        RETURN NULL;
    END metric_of;

    FUNCTION is_aggregate_label(p IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN p IN ('TOTAL','S/TOTAL','SUB TOTAL','SUBTOTAL','NATIONAL','SSF','LSF','CHANGE','RWANDA',
                     'KIGALI CITY','KIGALI','SOUTH','WEST','NORTH','EAST','SOUTHERN PROVINCE',
                     'WESTERN PROVINCE','NORTHERN PROVINCE','EASTERN PROVINCE')
            OR p LIKE 'NATIONAL%' OR p LIKE '%TOTAL%' OR REGEXP_LIKE(p, '^[0-9]{4} ?[ABC]?$')
            OR p LIKE 'CHANGE%' OR p LIKE '%(%)%' OR p LIKE '%SCALE FARMER%';
    END is_aggregate_label;

    FUNCTION is_category_label(p IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN p IN ('CEREALS','TUBERS AND ROOTS','TUBERS & ROOTS','BANANAS','BANANA','LEGUMES AND PULSES',
                     'LEGUMES & PULSES','BEAN','BEANS','VEGETABLES AND FRUITS','VEGETABLES & FRUITS',
                     'TOTAL','ALL CROPS');
    END is_category_label;

    FUNCTION use_category_of(p IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
            WHEN p LIKE 'SOLD%'                     THEN 'SOLD'
            WHEN p LIKE '%CONSUMPTION%'              THEN 'OWN_CONSUMPTION'
            WHEN p LIKE '%LOSS%'                     THEN 'POST_HARVEST_LOSS'
            WHEN p LIKE 'STORE%'                     THEN 'STORED'
            WHEN p LIKE 'SEED%'                      THEN 'SEEDS'
            WHEN p LIKE '%GIFT%'                     THEN 'GIFT'
            WHEN p LIKE '%WAGE%' OR p LIKE '%LABOUR%' THEN 'LABOUR_WAGES'
            WHEN p LIKE '%RENT%'                     THEN 'FARM_RENT'
            WHEN p LIKE '%BARTER%' OR p LIKE '%EXCHANG%' THEN 'BARTER'
            WHEN p LIKE '%FODDER%'                   THEN 'FODDER'
            WHEN p LIKE 'OTHER%'                     THEN 'OTHER'
        END;
    END use_category_of;

    PROCEDURE load_caches IS
        CURSOR c_districts IS SELECT district_id, district_name FROM districts;
        CURSOR c_aliases   IS SELECT alias_name, crop_id FROM crop_aliases;
        CURSOR c_crops     IS SELECT crop_id, max_yield_kg_ha FROM crops;
        CURSOR c_seasons   IS SELECT season_id, survey_year, season_code FROM seasons;
    BEGIN
        g_district.DELETE; g_crop.DELETE; g_maxyield.DELETE; g_season.DELETE; g_seen.DELETE;
        FOR r IN c_districts LOOP g_district(UPPER(r.district_name)) := r.district_id; END LOOP;
        FOR r IN c_aliases   LOOP g_crop(r.alias_name) := r.crop_id; END LOOP;
        FOR r IN c_crops     LOOP g_maxyield(TO_CHAR(r.crop_id)) := r.max_yield_kg_ha; END LOOP;
        FOR r IN c_seasons   LOOP g_season(r.survey_year || r.season_code) := r.season_id; END LOOP;
    END load_caches;

    -- ------------------------------------------------------------ main load
    PROCEDURE run_load(p_user_id IN NUMBER, p_run_id OUT NUMBER) IS
        CURSOR c_stage IS
            SELECT staging_id, table_title, row_label, col_group, col_label, raw_value
              FROM stg_nisr_raw
             WHERE load_status = 'NEW'
             ORDER BY staging_id;

        TYPE t_stage IS TABLE OF c_stage%ROWTYPE;
        v_rows t_stage;

        TYPE t_num  IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;
        TYPE t_vc   IS TABLE OF VARCHAR2(400) INDEX BY PLS_INTEGER;

        -- crop statistics (district x crop)
        s_metric t_vc;  s_season t_num; s_district t_num; s_crop t_num; s_value t_num;
        -- use of production (crop x use)
        u_season t_num; u_crop t_num; u_cat t_vc; u_value t_num;
        -- fertilizer (district x indicator_code x farmer type)
        f_season t_num; f_district t_num; f_type t_vc; f_ind t_vc; f_ft t_vc; f_value t_num;
        -- rejects and loaded staging ids
        r_stg t_num; r_cat t_vc; r_reason t_vc;
        l_stg t_num;

        v_cnt      NUMBER;
        v_read     NUMBER := 0;
        v_loaded   NUMBER := 0;
        v_rejected NUMBER := 0;

        -- per-row working variables
        v_metric  VARCHAR2(20);
        v_year    NUMBER;
        v_scode   VARCHAR2(1);
        v_season  NUMBER;
        v_rowlbl  VARCHAR2(200);
        v_collbl  VARCHAR2(200);
        v_grp     VARCHAR2(200);
        v_dist    NUMBER;
        v_crop    NUMBER;
        v_val     NUMBER;
        v_cat     VARCHAR2(30);
        v_reason  VARCHAR2(400);
        v_key     VARCHAR2(100);
        v_ucat    VARCHAR2(30);
        v_ind     VARCHAR2(12);
        v_ft      VARCHAR2(7);

        PROCEDURE reject(p_cat VARCHAR2, p_reason VARCHAR2) IS
        BEGIN
            v_cat := p_cat; v_reason := SUBSTR(p_reason, 1, 400);
        END reject;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RUN_ETL');

        SELECT COUNT(*) INTO v_cnt FROM stg_nisr_raw WHERE load_status = 'NEW';
        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20030, 'ETL: there are no NEW rows in STG_NISR_RAW. Load the CSV with SQL*Loader first, '
                                            || 'or call agri_etl_pkg.restage to load again.');
        END IF;

        INSERT INTO etl_load_runs (run_by) VALUES (p_user_id) RETURNING run_id INTO p_run_id;
        COMMIT;   -- the run is visible even if the load fails later

        load_caches;

        OPEN c_stage;
        LOOP
            FETCH c_stage BULK COLLECT INTO v_rows LIMIT c_batch_size;
            EXIT WHEN v_rows.COUNT = 0;

            s_metric.DELETE; s_season.DELETE; s_district.DELETE; s_crop.DELETE; s_value.DELETE;
            u_season.DELETE; u_crop.DELETE; u_cat.DELETE; u_value.DELETE;
            f_season.DELETE; f_district.DELETE; f_type.DELETE; f_ind.DELETE; f_ft.DELETE; f_value.DELETE;
            r_stg.DELETE; r_cat.DELETE; r_reason.DELETE; l_stg.DELETE;

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_cat := NULL; v_reason := NULL; v_dist := NULL; v_crop := NULL;
                v_ucat := NULL; v_ind := NULL; v_ft := NULL;
                v_metric := metric_of(v_rows(i).table_title);
                v_year   := TO_NUMBER(REGEXP_SUBSTR(v_rows(i).table_title, '(19|20)[0-9]{2}'));
                v_scode  := UPPER(REGEXP_SUBSTR(v_rows(i).table_title, 'Season\s*_?\s*([ABC])', 1, 1, 'i', 1));
                v_rowlbl := norm(v_rows(i).row_label);
                v_collbl := norm(v_rows(i).col_label);
                v_grp    := norm(v_rows(i).col_group);
                -- numbers typed as text with thousands separators ('1,234') are accepted
                v_val    := safe_number(REPLACE(v_rows(i).raw_value, ',', ''));
                v_season := NULL;
                IF v_year IS NOT NULL AND v_scode IS NOT NULL AND g_season.EXISTS(v_year || v_scode) THEN
                    v_season := g_season(v_year || v_scode);
                END IF;

                -- ---------- checks common to every table
                IF v_metric IS NULL THEN
                    reject('UNKNOWN_TABLE', 'Table title not recognised: ' || v_rows(i).table_title);
                ELSIF v_metric = 'VARIANT' THEN
                    reject('TABLE_VARIANT', 'Large-scale-farmer / site table repeats the main district table');
                ELSIF v_season IS NULL THEN
                    reject('NO_SEASON', 'Year/season not readable from title: ' || v_rows(i).table_title);
                ELSIF v_rowlbl IS NULL THEN
                    reject('MISSING_LABEL', 'Row has no district/crop label');
                ELSIF is_aggregate_label(v_rowlbl) THEN
                    reject('AGGREGATE_ROW', 'Row "' || v_rows(i).row_label || '" is a total/comparison row, not a district or crop');
                END IF;

                -- ---------- table-specific label checks
                IF v_cat IS NULL THEN
                    IF v_metric IN ('PRODUCTION','CULT_AREA','HARV_AREA','YIELD') THEN
                        IF is_category_label(v_collbl) THEN
                            reject('CATEGORY_SUBTOTAL', 'Column "' || v_rows(i).col_label || '" is a sum of other crop columns');
                        ELSIF NOT g_district.EXISTS(v_rowlbl) THEN
                            reject('UNKNOWN_DISTRICT', 'District "' || v_rows(i).row_label || '" is not one of the 30 districts');
                        ELSIF NOT g_crop.EXISTS(v_collbl) THEN
                            reject('UNMAPPED_CROP', 'Crop column "' || v_rows(i).col_label || '" has no entry in CROP_ALIASES');
                        ELSE
                            v_dist := g_district(v_rowlbl);
                            v_crop := g_crop(v_collbl);
                        END IF;
                    ELSIF v_metric = 'USE' THEN
                        v_ucat := use_category_of(v_collbl);
                        IF is_category_label(v_rowlbl) THEN
                            reject('CATEGORY_SUBTOTAL', 'Row "' || v_rows(i).row_label || '" is a crop group, not a crop');
                        ELSIF NOT g_crop.EXISTS(v_rowlbl) THEN
                            reject('UNMAPPED_CROP', 'Crop row "' || v_rows(i).row_label || '" has no entry in CROP_ALIASES');
                        ELSIF v_ucat IS NULL THEN
                            reject('UNKNOWN_COLUMN', 'Use-of-production column "' || v_rows(i).col_label || '" not recognised');
                        ELSE
                            v_crop := g_crop(v_rowlbl);
                        END IF;
                    ELSE  -- fertilizer
                        -- two layouts: (group = indicator, label = farmer type) or
                        --              (no group, label = indicator -> overall value)
                        IF v_grp IS NULL THEN
                            v_grp := v_collbl;
                            v_ft  := 'OVERALL';
                        ELSE
                            v_ft  := CASE WHEN v_collbl IN ('OVERALL','ALL','TOTAL') THEN 'OVERALL'
                                          WHEN v_collbl LIKE 'SSF%' OR v_collbl LIKE '%SMALL%' THEN 'SSF'
                                          WHEN v_collbl LIKE 'LSF%' OR v_collbl LIKE '%LARGE%' THEN 'LSF' END;
                        END IF;
                        v_ind := CASE WHEN v_grp LIKE '%FARMER%' THEN 'PCT_FARMERS'
                                      WHEN v_grp LIKE '%PLOT%'   THEN 'PCT_PLOTS'
                                      WHEN v_grp LIKE '%AREA%' OR v_grp LIKE '%LAND%' THEN 'PCT_AREA' END;
                        IF v_collbl = 'SITE' THEN
                            reject('TABLE_VARIANT', 'SITE column is a marshland-site sub-group, not a farmer type');
                        ELSIF NOT g_district.EXISTS(v_rowlbl) THEN
                            reject('UNKNOWN_DISTRICT', 'District "' || v_rows(i).row_label || '" is not one of the 30 districts');
                        ELSIF v_ind IS NULL OR v_ft IS NULL THEN
                            reject('UNKNOWN_COLUMN', 'Fertilizer column "' || v_rows(i).col_group || ' / ' || v_rows(i).col_label || '" not recognised');
                        ELSE
                            v_dist := g_district(v_rowlbl);
                        END IF;
                    END IF;
                END IF;

                -- ---------- value checks
                IF v_cat IS NULL THEN
                    IF TRIM(v_rows(i).raw_value) IS NULL OR TRIM(v_rows(i).raw_value) IN ('-','--','..','n/a','N/A') THEN
                        reject('MISSING_VALUE', 'Cell is empty or "-" (no estimate published)');
                    ELSIF v_val IS NULL THEN
                        reject('NON_NUMERIC', 'Value "' || v_rows(i).raw_value || '" is not a number');
                    ELSIF v_val < 0 THEN
                        reject('NEGATIVE_VALUE', 'Negative value ' || v_val || ' is impossible for ' || v_metric);
                    ELSIF v_metric IN ('USE','FERT_INORGANIC','FERT_ORGANIC') AND v_val > 100 THEN
                        reject('OUT_OF_RANGE', 'Percentage ' || ROUND(v_val, 3) || ' is above 100');
                    ELSIF v_metric = 'YIELD' AND v_val > g_maxyield(TO_CHAR(v_crop)) THEN
                        reject('OUTLIER', 'Yield ' || ROUND(v_val) || ' kg/ha is above the plausible maximum of ' ||
                                          g_maxyield(TO_CHAR(v_crop)) || ' kg/ha for this crop');
                    END IF;
                END IF;

                -- ---------- duplicates inside this run
                IF v_cat IS NULL THEN
                    v_key := v_metric || '|' || v_season || '|' || v_dist || '|' || v_crop || '|' || v_ucat || '|' || v_ind || '|' || v_ft;
                    IF g_seen.EXISTS(v_key) THEN
                        reject('DUPLICATE', 'Same ' || v_metric || ' value already loaded from staging row ' || g_seen(v_key));
                    ELSE
                        g_seen(v_key) := v_rows(i).staging_id;
                    END IF;
                END IF;

                -- ---------- route the row
                IF v_cat IS NOT NULL THEN
                    r_stg(r_stg.COUNT + 1)       := v_rows(i).staging_id;
                    r_cat(r_cat.COUNT + 1)       := v_cat;
                    r_reason(r_reason.COUNT + 1) := v_reason;
                ELSE
                    l_stg(l_stg.COUNT + 1) := v_rows(i).staging_id;
                    IF v_metric IN ('PRODUCTION','CULT_AREA','HARV_AREA','YIELD') THEN
                        s_metric(s_metric.COUNT + 1) := v_metric;
                        s_season(s_season.COUNT + 1) := v_season;
                        s_district(s_district.COUNT + 1) := v_dist;
                        s_crop(s_crop.COUNT + 1)     := v_crop;
                        s_value(s_value.COUNT + 1)   := v_val;
                    ELSIF v_metric = 'USE' THEN
                        u_season(u_season.COUNT + 1) := v_season;
                        u_crop(u_crop.COUNT + 1)     := v_crop;
                        u_cat(u_cat.COUNT + 1)       := v_ucat;
                        u_value(u_value.COUNT + 1)   := v_val;
                    ELSE
                        f_season(f_season.COUNT + 1)     := v_season;
                        f_district(f_district.COUNT + 1) := v_dist;
                        f_type(f_type.COUNT + 1)         := CASE v_metric WHEN 'FERT_INORGANIC' THEN 'INORGANIC' ELSE 'ORGANIC' END;
                        f_ind(f_ind.COUNT + 1)           := v_ind;
                        f_ft(f_ft.COUNT + 1)             := v_ft;
                        f_value(f_value.COUNT + 1)       := v_val;
                    END IF;
                END IF;
            END LOOP;

            -- ---------- bulk writes (FORALL)
            FORALL i IN 1 .. s_metric.COUNT
                MERGE INTO nisr_crop_stats t
                USING (SELECT s_season(i) season_id, s_district(i) district_id, s_crop(i) crop_id FROM dual) s
                   ON (t.season_id = s.season_id AND t.district_id = s.district_id AND t.crop_id = s.crop_id)
                 WHEN MATCHED THEN UPDATE SET
                      t.production_mt      = CASE s_metric(i) WHEN 'PRODUCTION' THEN s_value(i) ELSE t.production_mt END,
                      t.cultivated_area_ha = CASE s_metric(i) WHEN 'CULT_AREA'  THEN s_value(i) ELSE t.cultivated_area_ha END,
                      t.harvested_area_ha  = CASE s_metric(i) WHEN 'HARV_AREA'  THEN s_value(i) ELSE t.harvested_area_ha END,
                      t.yield_kg_ha        = CASE s_metric(i) WHEN 'YIELD'      THEN s_value(i) ELSE t.yield_kg_ha END,
                      t.run_id             = p_run_id
                 WHEN NOT MATCHED THEN INSERT
                      (season_id, district_id, crop_id, production_mt, cultivated_area_ha, harvested_area_ha, yield_kg_ha, run_id)
                      VALUES (s_season(i), s_district(i), s_crop(i),
                              CASE s_metric(i) WHEN 'PRODUCTION' THEN s_value(i) END,
                              CASE s_metric(i) WHEN 'CULT_AREA'  THEN s_value(i) END,
                              CASE s_metric(i) WHEN 'HARV_AREA'  THEN s_value(i) END,
                              CASE s_metric(i) WHEN 'YIELD'      THEN s_value(i) END,
                              p_run_id);

            FORALL i IN 1 .. u_season.COUNT
                MERGE INTO nisr_production_use t
                USING (SELECT u_season(i) season_id, u_crop(i) crop_id, u_cat(i) use_category FROM dual) s
                   ON (t.season_id = s.season_id AND t.crop_id = s.crop_id AND t.use_category = s.use_category)
                 WHEN MATCHED THEN UPDATE SET t.use_pct = u_value(i), t.run_id = p_run_id
                 WHEN NOT MATCHED THEN INSERT (season_id, crop_id, use_category, use_pct, run_id)
                      VALUES (u_season(i), u_crop(i), u_cat(i), u_value(i), p_run_id);

            FORALL i IN 1 .. f_season.COUNT
                MERGE INTO nisr_fertilizer_use t
                USING (SELECT f_season(i) season_id, f_district(i) district_id, f_type(i) fertilizer_type,
                              f_ind(i) indicator_code, f_ft(i) farmer_type FROM dual) s
                   ON (t.season_id = s.season_id AND t.district_id = s.district_id AND t.fertilizer_type = s.fertilizer_type
                       AND t.indicator_code = s.indicator_code AND t.farmer_type = s.farmer_type)
                 WHEN MATCHED THEN UPDATE SET t.pct_value = f_value(i), t.run_id = p_run_id
                 WHEN NOT MATCHED THEN INSERT (season_id, district_id, fertilizer_type, indicator_code, farmer_type, pct_value, run_id)
                      VALUES (f_season(i), f_district(i), f_type(i), f_ind(i), f_ft(i), f_value(i), p_run_id);

            FORALL i IN 1 .. r_stg.COUNT
                INSERT INTO etl_rejected_records (run_id, staging_id, reject_category, rejection_reason)
                VALUES (p_run_id, r_stg(i), r_cat(i), r_reason(i));

            FORALL i IN 1 .. r_stg.COUNT
                UPDATE stg_nisr_raw SET load_status = 'REJECTED', run_id = p_run_id WHERE staging_id = r_stg(i);

            FORALL i IN 1 .. l_stg.COUNT
                UPDATE stg_nisr_raw SET load_status = 'LOADED', run_id = p_run_id WHERE staging_id = l_stg(i);

            v_read     := v_read + v_rows.COUNT;
            v_loaded   := v_loaded + l_stg.COUNT;
            v_rejected := v_rejected + r_stg.COUNT;
        END LOOP;
        CLOSE c_stage;

        -- completing the run fires trg_etl_yield_drop_alert
        UPDATE etl_load_runs
           SET finished_at = SYSTIMESTAMP, rows_read = v_read, rows_loaded = v_loaded,
               rows_rejected = v_rejected, run_status = 'COMPLETED'
         WHERE run_id = p_run_id;

        agri_security_pkg.log_event(p_user_id, 'ETL_LOAD_RUNS', p_run_id, 'ETL_LOAD',
            'Read=' || v_read || ' Loaded=' || v_loaded || ' Rejected=' || v_rejected);
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_stage%ISOPEN THEN CLOSE c_stage; END IF;
            ROLLBACK;
            IF p_run_id IS NOT NULL THEN
                UPDATE etl_load_runs SET run_status = 'FAILED', finished_at = SYSTIMESTAMP WHERE run_id = p_run_id;
                COMMIT;
            END IF;
            RAISE;
    END run_load;

    PROCEDURE restage(p_user_id IN NUMBER) IS
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RUN_ETL');
        DELETE FROM etl_rejected_records;
        UPDATE stg_nisr_raw SET load_status = 'NEW', run_id = NULL;
        agri_security_pkg.log_event(p_user_id, 'STG_NISR_RAW', NULL, 'RESTAGE', SQL%ROWCOUNT || ' rows set back to NEW');
        COMMIT;
    END restage;

    PROCEDURE print_load_report(p_user_id IN NUMBER, p_run_id IN NUMBER DEFAULT NULL) IS
        v_run etl_load_runs%ROWTYPE;
        CURSOR c_rej(cp_run NUMBER) IS
            SELECT reject_category, COUNT(*) cnt, MIN(rejection_reason) example
              FROM etl_rejected_records WHERE run_id = cp_run
             GROUP BY reject_category ORDER BY cnt DESC;
        CURSOR c_loaded IS
            SELECT s.survey_year, COUNT(*) cnt,
                   COUNT(ncs.production_mt) prod, COUNT(ncs.harvested_area_ha) harv, COUNT(ncs.yield_kg_ha) yld
              FROM nisr_crop_stats ncs JOIN seasons s ON s.season_id = ncs.season_id
             GROUP BY s.survey_year ORDER BY s.survey_year;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RUN_ETL');
        BEGIN
            IF p_run_id IS NULL THEN
                SELECT * INTO v_run FROM etl_load_runs
                 WHERE run_id = (SELECT MAX(run_id) FROM etl_load_runs WHERE run_status = 'COMPLETED');
            ELSE
                SELECT * INTO v_run FROM etl_load_runs WHERE run_id = p_run_id;
            END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20031, 'ETL run ' || NVL(TO_CHAR(p_run_id), '(latest)') || ' not found.');
        END;

        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE(' ETL LOAD REPORT - run ' || v_run.run_id || ' (' || v_run.run_status || ')  ' ||
                             TO_CHAR(v_run.started_at, 'DD-Mon-YYYY HH24:MI'));
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from staging', 40)  || LPAD(TO_CHAR(v_run.rows_read, '999,999'), 10));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded (clean)', 40)     || LPAD(TO_CHAR(v_run.rows_loaded, '999,999'), 10) ||
                             '  (' || ROUND(v_run.rows_loaded / NULLIF(v_run.rows_read, 0) * 100, 1) || '%)');
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected (kept with reason)', 40) || LPAD(TO_CHAR(v_run.rows_rejected, '999,999'), 10));
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE(RPAD('REJECT CATEGORY', 20) || LPAD('ROWS', 8) || '  EXAMPLE REASON');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
        FOR r IN c_rej(v_run.run_id) LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.reject_category, 20) || LPAD(r.cnt, 8) || '  ' || SUBSTR(r.example, 1, 48));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('NISR_CROP_STATS rows per survey year (district x crop x season):');
        DBMS_OUTPUT.PUT_LINE(RPAD('YEAR', 6) || LPAD('ROWS', 8) || LPAD('PROD', 8) || LPAD('AREA', 8) || LPAD('YIELD', 8));
        FOR r IN c_loaded LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.survey_year, 6) || LPAD(r.cnt, 8) || LPAD(r.prod, 8) || LPAD(r.harv, 8) || LPAD(r.yld, 8));
        END LOOP;
        SELECT COUNT(*) INTO v_run.rows_read FROM nisr_production_use;
        DBMS_OUTPUT.PUT_LINE('NISR_PRODUCTION_USE rows : ' || v_run.rows_read);
        SELECT COUNT(*) INTO v_run.rows_read FROM nisr_fertilizer_use;
        DBMS_OUTPUT.PUT_LINE('NISR_FERTILIZER_USE rows : ' || v_run.rows_read);
        SELECT COUNT(*) INTO v_run.rows_read FROM alerts WHERE alert_type = 'YIELD_DROP';
        DBMS_OUTPUT.PUT_LINE('YIELD_DROP alerts raised : ' || v_run.rows_read);
    END print_load_report;

END agri_etl_pkg;
/
SHOW ERRORS
PROMPT === 05_etl_pkg.sql completed ===
