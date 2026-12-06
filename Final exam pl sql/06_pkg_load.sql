-- =============================================================
-- Clean Water Access Tracker
-- File   : 06_pkg_load.sql
-- Purpose: Load and clean the real DHS data.
--   1. Copy the CSV rows (external tables) into staging tables.
--   2. Read staging 1000 rows at a time (cursor + BULK COLLECT).
--   3. Check and fix each row:
--        good rows  -> saved with FORALL into HOUSEHOLDS / HOUSEHOLD_MEMBERS
--        bad rows   -> saved in REJECTED_ROWS with the reason
--        each fix   -> counted in LOAD_FIX_COUNTS
--   4. Update the % of unsafe water and no toilet per district.
--   5. Print a report: read, loaded, rejected, fixed.
-- Run   : SET SERVEROUTPUT ON
--         EXEC pkg_load.run_load(1);
--         EXEC pkg_load.run_load(1, 'Y');   (Y = delete old data first)
--
-- Problems found in the data and what we do:
--   district name in lower case ('nyamagabe') -> FIX: match to 'Nyamagabe'
--   minutes = 996 (water at home)             -> FIX: 0 minutes
--   minutes = 998 (don't know)                -> FIX: empty
--   treats water = 8 (don't know)             -> FIX: empty
--   weight stored x 1,000,000                 -> FIX: divide by 1,000,000
--   age = 98 (don't know)                     -> FIX: empty
--   education = 8 (don't know)                -> FIX: empty
--   duplicate id, unknown district, unknown water source,
--   unknown toilet, minutes above 600, bad household size,
--   member of unknown household, duplicate member -> REJECT with reason
-- =============================================================
CREATE OR REPLACE PACKAGE pkg_load AS
  PROCEDURE run_load(p_user_id NUMBER, p_reset VARCHAR2 DEFAULT 'N');
  PROCEDURE print_report(p_load_id NUMBER);
  PROCEDURE update_district_stats;
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

  g_load_id   NUMBER;
  g_loaded    NUMBER;
  g_rejected  NUMBER;
  g_fixed     NUMBER;

  FUNCTION to_num(p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(TRIM(p_text));
  EXCEPTION
    WHEN VALUE_ERROR THEN
      RETURN NULL;
  END to_num;

  PROCEDURE add_fix(p_code VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    UPDATE load_fix_counts
    SET row_count = row_count + 1
    WHERE load_id = g_load_id
    AND fix_code = p_code;

    IF SQL%ROWCOUNT = 0 THEN
      INSERT INTO load_fix_counts (load_id, fix_code, fix_text, row_count)
      VALUES (g_load_id, p_code, p_text, 1);
    END IF;
  END add_fix;

  PROCEDURE reject_row(p_table VARCHAR2, p_stg_id NUMBER, p_hhid VARCHAR2,
                       p_raw VARCHAR2, p_code VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    INSERT INTO rejected_rows (load_id, source_table, stg_id, hhid, raw_row, reason_code, reason_text)
    VALUES (g_load_id, p_table, p_stg_id, p_hhid, SUBSTR(p_raw, 1, 400), p_code, SUBSTR(p_text, 1, 300));
    g_rejected := g_rejected + 1;
  END reject_row;

  PROCEDURE load_households IS
    CURSOR c_stg IS
      SELECT * FROM stg_households_raw ORDER BY stg_id;

    TYPE t_stg_list  IS TABLE OF stg_households_raw%ROWTYPE;
    TYPE t_good_list IS TABLE OF households%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_seen_list IS TABLE OF NUMBER INDEX BY VARCHAR2(40);

    v_rows   t_stg_list;
    v_good   t_good_list;
    v_seen   t_seen_list;
    v_hh     households%ROWTYPE;
    v_empty  households%ROWTYPE;
    v_ok     BOOLEAN;
    v_fixed  BOOLEAN;
    v_code   VARCHAR2(30);
    v_text   VARCHAR2(300);
    v_raw    VARCHAR2(400);
    v_prov   NUMBER;
    v_name   VARCHAR2(40);
    v_count  NUMBER;
    n        PLS_INTEGER;
  BEGIN
    FOR h IN (SELECT dhs_case_id FROM households) LOOP
      v_seen(h.dhs_case_id) := 1;
    END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT 1000;
      EXIT WHEN v_rows.COUNT = 0;

      v_good.DELETE;
      n := 0;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_ok    := TRUE;
        v_fixed := FALSE;
        v_hh    := v_empty;
        v_raw   := v_rows(i).hhid || '|' || v_rows(i).district_name || '|' || v_rows(i).water_source || '|' ||
                   v_rows(i).minutes_water || '|' || v_rows(i).toilet_type || '|' || v_rows(i).hh_size;

        v_hh.dhs_case_id := REGEXP_REPLACE(TRIM(v_rows(i).hhid), ' +', ' ');

        IF v_hh.dhs_case_id IS NULL THEN
          v_ok := FALSE; v_code := 'MISSING_ID'; v_text := 'Household ID is empty';
        ELSIF v_seen.EXISTS(v_hh.dhs_case_id) THEN
          v_ok := FALSE; v_code := 'DUPLICATE_ROW'; v_text := 'Household ' || v_hh.dhs_case_id || ' is already loaded';
        END IF;

        IF v_ok THEN
          BEGIN
            SELECT district_id, province_id, district_name
            INTO v_hh.district_id, v_prov, v_name
            FROM districts
            WHERE UPPER(district_name) = UPPER(TRIM(v_rows(i).district_name));

            IF v_name <> TRIM(v_rows(i).district_name) THEN
              add_fix('DISTRICT_NAME_CASE', 'District name in lower case, matched to the official name');
              v_fixed := TRUE;
            END IF;
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              v_ok := FALSE; v_code := 'UNKNOWN_DISTRICT';
              v_text := 'District "' || v_rows(i).district_name || '" is not one of the 30 districts (rule R2)';
          END;
        END IF;

        IF v_ok THEN
          IF TRIM(v_rows(i).area_code) = '1' THEN
            v_hh.area_type := 'U';
          ELSIF TRIM(v_rows(i).area_code) = '2' THEN
            v_hh.area_type := 'R';
          ELSE
            v_ok := FALSE; v_code := 'BAD_AREA'; v_text := 'Urban/rural code must be 1 or 2';
          END IF;
        END IF;

        IF v_ok THEN
          v_hh.source_code := to_num(v_rows(i).water_source);
          SELECT COUNT(*) INTO v_count FROM water_sources WHERE source_code = v_hh.source_code;
          IF v_count = 0 THEN
            v_ok := FALSE; v_code := 'UNKNOWN_SOURCE';
            v_text := 'Water source "' || v_rows(i).water_source || '" is not an allowed type (rule R3)';
          END IF;
        END IF;

        IF v_ok THEN
          v_hh.minutes_to_water  := to_num(v_rows(i).minutes_water);
          v_hh.water_on_premises := 'N';

          IF v_hh.minutes_to_water = pkg_rules.c_dhs_on_premises THEN
            v_hh.minutes_to_water  := 0;
            v_hh.water_on_premises := 'Y';
            add_fix('MINUTES_996', 'Code 996 (water at home) saved as 0 minutes');
            v_fixed := TRUE;
          ELSIF v_hh.minutes_to_water = pkg_rules.c_dhs_dont_know THEN
            v_hh.minutes_to_water := NULL;
            add_fix('MINUTES_998', 'Code 998 (don''t know) saved as empty');
            v_fixed := TRUE;
          ELSIF v_hh.minutes_to_water > pkg_rules.c_max_minutes OR v_hh.minutes_to_water < 0 THEN
            v_ok := FALSE; v_code := 'BAD_MINUTES';
            v_text := 'Minutes to water ' || v_hh.minutes_to_water || ' is outside 0 to ' || pkg_rules.c_max_minutes || ' (rule R1)';
          END IF;
        END IF;

        IF v_ok THEN
          IF TRIM(v_rows(i).treats_water) = '1' THEN
            v_hh.treats_water := 'Y';
          ELSIF TRIM(v_rows(i).treats_water) = '0' THEN
            v_hh.treats_water := 'N';
          ELSE
            v_hh.treats_water := NULL;
            add_fix('TREAT_UNKNOWN', 'Water treatment code 8 (don''t know) saved as empty');
            v_fixed := TRUE;
          END IF;

          IF TRIM(v_rows(i).electricity) = '1' THEN
            v_hh.has_electricity := 'Y';
          ELSIF TRIM(v_rows(i).electricity) = '0' THEN
            v_hh.has_electricity := 'N';
          ELSE
            v_hh.has_electricity := NULL;
            add_fix('ELECTRICITY_UNKNOWN', 'Electricity code missing, saved as empty');
            v_fixed := TRUE;
          END IF;
        END IF;

        IF v_ok THEN
          v_hh.toilet_code := to_num(v_rows(i).toilet_type);
          SELECT COUNT(*) INTO v_count FROM toilet_types WHERE toilet_code = v_hh.toilet_code;
          IF v_count = 0 THEN
            v_ok := FALSE; v_code := 'UNKNOWN_TOILET';
            v_text := 'Toilet code "' || v_rows(i).toilet_type || '" is not an allowed type';
          END IF;
        END IF;

        IF v_ok THEN
          v_hh.household_size := to_num(v_rows(i).hh_size);
          IF v_hh.household_size IS NULL
             OR v_hh.household_size < pkg_rules.c_min_hh_size
             OR v_hh.household_size > pkg_rules.c_max_hh_size THEN
            v_ok := FALSE; v_code := 'BAD_HH_SIZE';
            v_text := 'Household size "' || v_rows(i).hh_size || '" must be 1 to 50 (rule R2)';
          END IF;
        END IF;

        IF v_ok THEN
          v_hh.sample_weight := to_num(v_rows(i).weight_raw) / 1000000;
          IF v_hh.sample_weight IS NULL OR v_hh.sample_weight <= 0 THEN
            v_ok := FALSE; v_code := 'BAD_WEIGHT'; v_text := 'Sample weight must be a positive number';
          ELSE
            add_fix('WEIGHT_UNITS', 'Sample weight divided by 1,000,000');
          END IF;
        END IF;

        IF v_ok THEN
          n := n + 1;
          v_hh.load_id := g_load_id;
          v_good(n) := v_hh;
          v_seen(v_hh.dhs_case_id) := 1;
          IF v_fixed THEN
            g_fixed := g_fixed + 1;
          END IF;
        ELSE
          reject_row('STG_HOUSEHOLDS_RAW', v_rows(i).stg_id, v_hh.dhs_case_id, v_raw, v_code, v_text);
        END IF;
      END LOOP;

      FORALL i IN 1 .. n
        INSERT INTO households
          (dhs_case_id, district_id, area_type, source_code, minutes_to_water, water_on_premises,
           treats_water, toilet_code, has_electricity, household_size, sample_weight, load_id)
        VALUES
          (v_good(i).dhs_case_id, v_good(i).district_id, v_good(i).area_type, v_good(i).source_code,
           v_good(i).minutes_to_water, v_good(i).water_on_premises, v_good(i).treats_water,
           v_good(i).toilet_code, v_good(i).has_electricity, v_good(i).household_size,
           v_good(i).sample_weight, v_good(i).load_id);

      g_loaded := g_loaded + n;
    END LOOP;
    CLOSE c_stg;
  END load_households;

  PROCEDURE load_members IS
    CURSOR c_stg IS
      SELECT * FROM stg_members_raw ORDER BY stg_id;

    TYPE t_stg_list  IS TABLE OF stg_members_raw%ROWTYPE;
    TYPE t_good_list IS TABLE OF household_members%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_seen_list IS TABLE OF NUMBER INDEX BY VARCHAR2(60);

    v_rows   t_stg_list;
    v_good   t_good_list;
    v_seen   t_seen_list;
    v_m      household_members%ROWTYPE;
    v_empty  household_members%ROWTYPE;
    v_id     VARCHAR2(40);
    v_key    VARCHAR2(60);
    v_ok     BOOLEAN;
    v_fixed  BOOLEAN;
    v_code   VARCHAR2(30);
    v_text   VARCHAR2(300);
    v_raw    VARCHAR2(400);
    n        PLS_INTEGER;
  BEGIN
    FOR m IN (SELECT h.dhs_case_id || '#' || hm.line_no AS member_key
              FROM household_members hm
              JOIN households h ON h.household_id = hm.household_id) LOOP
      v_seen(m.member_key) := 1;
    END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT 1000;
      EXIT WHEN v_rows.COUNT = 0;

      v_good.DELETE;
      n := 0;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_ok    := TRUE;
        v_fixed := FALSE;
        v_m     := v_empty;
        v_raw   := v_rows(i).hhid || '|' || v_rows(i).line_no || '|' || v_rows(i).sex_code || '|' ||
                   v_rows(i).age_raw || '|' || v_rows(i).edu_code;

        v_id         := REGEXP_REPLACE(TRIM(v_rows(i).hhid), ' +', ' ');
        v_m.line_no  := to_num(v_rows(i).line_no);
        v_key        := v_id || '#' || v_m.line_no;

        BEGIN
          SELECT household_id INTO v_m.household_id
          FROM households
          WHERE dhs_case_id = v_id;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            v_ok := FALSE; v_code := 'UNKNOWN_HOUSEHOLD';
            v_text := 'Member belongs to household "' || v_id || '" which was not loaded';
        END;

        IF v_ok AND v_seen.EXISTS(v_key) THEN
          v_ok := FALSE; v_code := 'DUPLICATE_MEMBER';
          v_text := 'Member ' || v_m.line_no || ' of household ' || v_id || ' is already loaded';
        END IF;

        IF v_ok THEN
          IF TRIM(v_rows(i).sex_code) = '1' THEN
            v_m.sex := 'M';
          ELSIF TRIM(v_rows(i).sex_code) = '2' THEN
            v_m.sex := 'F';
          ELSE
            v_ok := FALSE; v_code := 'BAD_SEX_CODE'; v_text := 'Sex code must be 1 or 2';
          END IF;
        END IF;

        IF v_ok THEN
          v_m.age_years := to_num(v_rows(i).age_raw);
          IF v_m.age_years IS NULL OR v_m.age_years > pkg_rules.c_max_age THEN
            v_m.age_years := NULL;
            add_fix('AGE_UNKNOWN', 'Age code 98 (don''t know) saved as empty');
            v_fixed := TRUE;
          END IF;

          IF TRIM(v_rows(i).edu_code) = '0' THEN
            v_m.education_level := 'NONE';
          ELSIF TRIM(v_rows(i).edu_code) = '1' THEN
            v_m.education_level := 'PRIMARY';
          ELSIF TRIM(v_rows(i).edu_code) = '2' THEN
            v_m.education_level := 'SECONDARY';
          ELSIF TRIM(v_rows(i).edu_code) = '3' THEN
            v_m.education_level := 'HIGHER';
          ELSE
            v_m.education_level := NULL;
            add_fix('EDUCATION_UNKNOWN', 'Education code 8 (don''t know) saved as empty');
            v_fixed := TRUE;
          END IF;

          IF TRIM(v_rows(i).usual_resident) = '0' THEN
            v_m.is_usual_resident := 'N';
          ELSE
            v_m.is_usual_resident := 'Y';
          END IF;
        END IF;

        IF v_ok THEN
          n := n + 1;
          v_m.load_id := g_load_id;
          v_good(n) := v_m;
          v_seen(v_key) := 1;
          IF v_fixed THEN
            g_fixed := g_fixed + 1;
          END IF;
        ELSE
          reject_row('STG_MEMBERS_RAW', v_rows(i).stg_id, v_id, v_raw, v_code, v_text);
        END IF;
      END LOOP;

      FORALL i IN 1 .. n
        INSERT INTO household_members
          (household_id, line_no, sex, age_years, education_level, is_usual_resident, load_id)
        VALUES
          (v_good(i).household_id, v_good(i).line_no, v_good(i).sex, v_good(i).age_years,
           v_good(i).education_level, v_good(i).is_usual_resident, v_good(i).load_id);

      g_loaded := g_loaded + n;
    END LOOP;
    CLOSE c_stg;
  END load_members;

  PROCEDURE update_district_stats IS
  BEGIN
    UPDATE districts d
    SET total_households = (
          SELECT COUNT(*) FROM households h
          WHERE h.district_id = d.district_id),
        unsafe_water_pct = NVL((
          SELECT ROUND(100 * SUM(CASE WHEN w.safety_class = 'UNSAFE' THEN h.sample_weight ELSE 0 END)
                           / SUM(h.sample_weight), 2)
          FROM households h
          JOIN water_sources w ON w.source_code = h.source_code
          WHERE h.district_id = d.district_id), 0),
        no_toilet_pct = NVL((
          SELECT ROUND(100 * SUM(CASE WHEN t.is_improved = 'N' THEN h.sample_weight ELSE 0 END)
                           / SUM(h.sample_weight), 2)
          FROM households h
          JOIN toilet_types t ON t.toilet_code = h.toilet_code
          WHERE h.district_id = d.district_id), 0);
  END update_district_stats;

  PROCEDURE run_load(p_user_id NUMBER, p_reset VARCHAR2 DEFAULT 'N') IS
    v_read_hh   NUMBER;
    v_read_mem  NUMBER;
  BEGIN
    g_load_id := NULL;
    pkg_access.check_access(p_user_id, 'LOAD_DATA');

    INSERT INTO load_runs (source_file, loaded_by)
    VALUES ('households_raw.csv, members_raw.csv', pkg_access.current_username)
    RETURNING load_id INTO g_load_id;
    COMMIT;

    g_loaded   := 0;
    g_rejected := 0;
    g_fixed    := 0;

    IF p_reset = 'Y' THEN
      DELETE FROM households;
    END IF;

    DELETE FROM stg_households_raw;
    DELETE FROM stg_members_raw;

    INSERT INTO stg_households_raw
      (hhid, district_name, province_code, area_code, water_source, minutes_water,
       treats_water, toilet_type, electricity, hh_size, weight_raw, load_id)
    SELECT hhid, district_name, province_code, area_code, water_source, minutes_water,
           treats_water, toilet_type, electricity, hh_size, weight_raw, g_load_id
    FROM stg_households_ext;
    v_read_hh := SQL%ROWCOUNT;

    INSERT INTO stg_members_raw
      (hhid, line_no, usual_resident, sex_code, age_raw, edu_code, load_id)
    SELECT hhid, line_no, usual_resident, sex_code, age_raw, edu_code, g_load_id
    FROM stg_members_ext;
    v_read_mem := SQL%ROWCOUNT;

    load_households;
    load_members;
    update_district_stats;

    UPDATE load_runs
    SET finished_at   = SYSTIMESTAMP,
        rows_read     = v_read_hh + v_read_mem,
        rows_loaded   = g_loaded,
        rows_rejected = g_rejected,
        rows_fixed    = g_fixed,
        status        = 'DONE'
    WHERE load_id = g_load_id;

    INSERT INTO audit_log (table_name, record_id, action, column_name, new_value, done_by)
    VALUES ('LOAD_RUNS', TO_CHAR(g_load_id), 'INSERT', 'ROWS_LOADED',
            g_loaded || ' loaded, ' || g_rejected || ' rejected', pkg_access.current_username);

    COMMIT;
    print_report(g_load_id);

  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF g_load_id IS NOT NULL THEN
        UPDATE load_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP
        WHERE load_id = g_load_id;
        COMMIT;
      END IF;
      RAISE;
  END run_load;

  PROCEDURE print_report(p_load_id NUMBER) IS
    v_run      load_runs%ROWTYPE;
    v_flagged  NUMBER;
  BEGIN
    SELECT * INTO v_run FROM load_runs WHERE load_id = p_load_id;

    SELECT COUNT(*) INTO v_flagged
    FROM districts
    WHERE unsafe_water_pct > pkg_rules.c_unsafe_flag_pct;

    DBMS_OUTPUT.PUT_LINE('========== LOAD REPORT (run ' || v_run.load_id || ') ==========');
    DBMS_OUTPUT.PUT_LINE('Loaded by     : ' || v_run.loaded_by);
    DBMS_OUTPUT.PUT_LINE('Status        : ' || v_run.status);
    DBMS_OUTPUT.PUT_LINE('Rows read     : ' || v_run.rows_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded   : ' || v_run.rows_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected : ' || v_run.rows_rejected);
    DBMS_OUTPUT.PUT_LINE('Rows fixed    : ' || v_run.rows_fixed);

    DBMS_OUTPUT.PUT_LINE('--- Rejected by reason ---');
    FOR r IN (SELECT reason_code, COUNT(*) AS total
              FROM rejected_rows
              WHERE load_id = p_load_id
              GROUP BY reason_code
              ORDER BY total DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.reason_code, 20) || ' : ' || r.total);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Fixes made ---');
    FOR f IN (SELECT fix_code, row_count, fix_text
              FROM load_fix_counts
              WHERE load_id = p_load_id
              ORDER BY row_count DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(f.fix_code, 20) || ' : ' || RPAD(f.row_count, 7) || f.fix_text);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Districts with more than ' || pkg_rules.c_unsafe_flag_pct ||
                         '% unsafe water: ' || v_flagged || ' of 30');
  END print_report;

END pkg_load;
/

SET SERVEROUTPUT ON
EXEC pkg_load.run_load(1);