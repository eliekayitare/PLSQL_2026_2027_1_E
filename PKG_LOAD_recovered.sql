
  CREATE OR REPLACE EDITIONABLE PACKAGE "EICV7"."PKG_LOAD" AS
  PROCEDURE load_households;
  PROCEDURE load_poverty;
  PROCEDURE load_services;
  PROCEDURE load_persons;
  PROCEDURE run_all;
  PROCEDURE clear_loaded_data;
END pkg_load;

CREATE OR REPLACE EDITIONABLE PACKAGE BODY "EICV7"."PKG_LOAD" AS

  -- Rule limits: change a value here to change the rule everywhere
  c_batch_size  CONSTANT PLS_INTEGER := 1000;
  c_min_hh_size CONSTANT NUMBER := 1;
  c_max_hh_size CONSTANT NUMBER := 20;
  c_min_age     CONSTANT NUMBER := 0;
  c_max_age     CONSTANT NUMBER := 110;

  TYPE t_text_tab  IS TABLE OF VARCHAR2(1000) INDEX BY PLS_INTEGER;
  TYPE t_flag_num  IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  TYPE t_flag_txt  IS TABLE OF BOOLEAN INDEX BY VARCHAR2(40);
  TYPE t_count_tab IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(40);

  -- Shared state for the current load run
  g_rej_source VARCHAR2(40);
  g_rej_key    t_text_tab;
  g_rej_reason t_text_tab;
  g_rej_raw    t_text_tab;
  g_reason_cnt t_count_tab;
  g_read       PLS_INTEGER;
  g_loaded     PLS_INTEGER;
  g_rejected   PLS_INTEGER;

  -- Reset the counters and rejected-row lists before each load
  PROCEDURE start_run(p_source IN VARCHAR2) IS
  BEGIN
    g_rej_source := p_source;
    g_read := 0;
    g_loaded := 0;
    g_rejected := 0;
    g_rej_key.DELETE;
    g_rej_reason.DELETE;
    g_rej_raw.DELETE;
    g_reason_cnt.DELETE;
  END start_run;

  -- Remember one rejected row and count its reason
  PROCEDURE reject_row(p_key IN VARCHAR2, p_reason IN VARCHAR2, p_raw IN VARCHAR2) IS
    k PLS_INTEGER := g_rej_key.COUNT + 1;
  BEGIN
    g_rej_key(k)    := p_key;
    g_rej_reason(k) := p_reason;
    g_rej_raw(k)    := p_raw;
    IF g_reason_cnt.EXISTS(p_reason) THEN
      g_reason_cnt(p_reason) := g_reason_cnt(p_reason) + 1;
    ELSE
      g_reason_cnt(p_reason) := 1;
    END IF;
  END reject_row;

  -- Write all remembered rejected rows into LOAD_REJECT in one go
  PROCEDURE flush_rejects IS
  BEGIN
    IF g_rej_key.COUNT > 0 THEN
      FORALL i IN 1 .. g_rej_key.COUNT
        INSERT INTO load_reject (source_table, record_key, reason, raw_data)
        VALUES (g_rej_source, g_rej_key(i), g_rej_reason(i), g_rej_raw(i));
      g_rejected := g_rejected + g_rej_key.COUNT;
      g_rej_key.DELETE;
      g_rej_reason.DELETE;
      g_rej_raw.DELETE;
    END IF;
  END flush_rejects;

  PROCEDURE print_report(p_title IN VARCHAR2) IS
    v_reason VARCHAR2(40);
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- ' || p_title || ' ---');
    DBMS_OUTPUT.PUT_LINE('Rows read ......... ' || g_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded ....... ' || g_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected ..... ' || g_rejected);
    v_reason := g_reason_cnt.FIRST;
    WHILE v_reason IS NOT NULL LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || v_reason || ' ........ ' || g_reason_cnt(v_reason));
      v_reason := g_reason_cnt.NEXT(v_reason);
    END LOOP;
  END print_report;

  ---------------------------------------------------------------------------
  -- 1. HOUSEHOLDS
  ---------------------------------------------------------------------------
  PROCEDURE load_households IS
    CURSOR c_src IS
      SELECT hhid, district, ur, member FROM eicv7_poverty ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src      t_src_tab;
    v_good     t_row_tab;
    v_district t_flag_num;
    v_area     t_flag_num;
    v_seen     t_flag_txt;
    v_key      VARCHAR2(40);
    n          PLS_INTEGER;
  BEGIN
    start_run('EICV7_POVERTY');
    FOR d IN (SELECT district_id FROM district) LOOP
      v_district(d.district_id) := TRUE;
    END LOOP;
    FOR a IN (SELECT area_type_id FROM area_type) LOOP
      v_area(a.area_type_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).member IS NULL
              OR v_src(i).member NOT BETWEEN c_min_hh_size AND c_max_hh_size THEN
          reject_row(v_key, 'BAD_HH_SIZE', 'member=' || v_src(i).member);
        ELSIF v_src(i).district IS NULL OR NOT v_district.EXISTS(v_src(i).district) THEN
          reject_row(v_key, 'UNKNOWN_DISTRICT', 'district=' || v_src(i).district);
        ELSIF v_src(i).ur IS NULL OR NOT v_area.EXISTS(v_src(i).ur) THEN
          reject_row(v_key, 'UNKNOWN_AREA', 'ur=' || v_src(i).ur);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).household_id := v_key;
          v_good(n).district_id  := v_src(i).district;
          v_good(n).area_type_id := v_src(i).ur;
          v_good(n).hh_size      := v_src(i).member;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('HOUSEHOLD LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20100, 'Household load failed: ' || SQLERRM);
  END load_households;

  ---------------------------------------------------------------------------
  -- 2. POVERTY STATUS
  ---------------------------------------------------------------------------
  PROCEDURE load_poverty IS
    CURSOR c_src IS
      SELECT hhid, poverty, sol_jan, quintile FROM eicv7_poverty ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_poverty_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src    t_src_tab;
    v_good   t_row_tab;
    v_hh     t_flag_txt;
    v_seen   t_flag_txt;
    v_key    VARCHAR2(40);
    v_status VARCHAR2(20);
    n        PLS_INTEGER;
  BEGIN
    start_run('EICV7_POVERTY');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_key) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_key);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).poverty IS NULL OR v_src(i).poverty NOT IN (1, 2, 3) THEN
          reject_row(v_key, 'BAD_POVERTY_CODE', 'poverty=' || v_src(i).poverty);
        ELSIF v_src(i).sol_jan IS NULL OR v_src(i).sol_jan < 0 THEN
          reject_row(v_key, 'BAD_CONSUMPTION', 'sol_jan=' || v_src(i).sol_jan);
        ELSIF v_src(i).quintile IS NULL OR v_src(i).quintile NOT BETWEEN 1 AND 5 THEN
          reject_row(v_key, 'BAD_QUINTILE', 'quintile=' || v_src(i).quintile);
        ELSE
          v_status := CASE v_src(i).poverty
                        WHEN 1 THEN 'EXTREME_POOR'
                        WHEN 2 THEN 'POOR'
                        ELSE 'NON_POOR'
                      END;
          -- Rule: the status must agree with the poverty lines
          IF eicv7_classify_poverty(v_src(i).sol_jan) <> v_status THEN
            reject_row(v_key, 'STATUS_MISMATCH',
                       'poverty=' || v_src(i).poverty || ' sol_jan=' || v_src(i).sol_jan);
          ELSE
            v_seen(v_key) := TRUE;
            n := v_good.COUNT + 1;
            v_good(n).household_id   := v_key;
            v_good(n).poverty_status := v_status;
            v_good(n).consumption    := v_src(i).sol_jan;
            v_good(n).quintile       := v_src(i).quintile;
          END IF;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_poverty_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('POVERTY LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20101, 'Poverty load failed: ' || SQLERRM);
  END load_poverty;

  ---------------------------------------------------------------------------
  -- 3. SERVICES (water and lighting)
  ---------------------------------------------------------------------------
  PROCEDURE load_services IS
    CURSOR c_src IS
      SELECT hhid, s5cq3, s5cq16 FROM eicv7_household ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_service%ROWTYPE INDEX BY PLS_INTEGER;
    v_src   t_src_tab;
    v_good  t_row_tab;
    v_hh    t_flag_txt;
    v_seen  t_flag_txt;
    v_water t_flag_num;
    v_elec  t_flag_num;
    v_key   VARCHAR2(40);
    n       PLS_INTEGER;
  BEGIN
    start_run('EICV7_HOUSEHOLD');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;
    FOR w IN (SELECT water_source_id FROM water_source) LOOP
      v_water(w.water_source_id) := TRUE;
    END LOOP;
    FOR e IN (SELECT electricity_type_id FROM electricity_type) LOOP
      v_elec(e.electricity_type_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_key) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_key);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).s5cq3 IS NULL OR NOT v_water.EXISTS(v_src(i).s5cq3) THEN
          reject_row(v_key, 'UNKNOWN_WATER', 's5cq3=' || v_src(i).s5cq3);
        ELSIF v_src(i).s5cq16 IS NULL OR NOT v_elec.EXISTS(v_src(i).s5cq16) THEN
          reject_row(v_key, 'UNKNOWN_LIGHTING', 's5cq16=' || v_src(i).s5cq16);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).household_id        := v_key;
          v_good(n).water_source_id     := v_src(i).s5cq3;
          v_good(n).electricity_type_id := v_src(i).s5cq16;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_service VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('SERVICES LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20102, 'Services load failed: ' || SQLERRM);
  END load_services;

  ---------------------------------------------------------------------------
  -- 4. PERSONS
  ---------------------------------------------------------------------------
  PROCEDURE load_persons IS
    CURSOR c_src IS
      SELECT hhid, pid, s1q1, s1q3y, s4aq2 FROM eicv7_person ORDER BY hhid, pid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF person_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src  t_src_tab;
    v_good t_row_tab;
    v_hh   t_flag_txt;
    v_seen t_flag_txt;
    v_edu  t_flag_num;
    v_key  VARCHAR2(40);
    v_hkey VARCHAR2(40);
    v_level NUMBER;
    n      PLS_INTEGER;
  BEGIN
    start_run('EICV7_PERSON');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;
    FOR e IN (SELECT education_level_id FROM education_level) LOOP
      v_edu(e.education_level_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_hkey := TO_CHAR(v_src(i).hhid);
        v_key  := TO_CHAR(v_src(i).hhid) || '-' || TO_CHAR(v_src(i).pid);
        -- Rule: a missing education level means the person never attended school
        v_level := NVL(v_src(i).s4aq2, 0);

        IF v_src(i).hhid IS NULL OR v_src(i).pid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_hkey) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_hkey);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'person=' || v_key);
        ELSIF v_src(i).s1q1 IS NULL OR v_src(i).s1q1 NOT IN (1, 2) THEN
          reject_row(v_key, 'BAD_SEX', 's1q1=' || v_src(i).s1q1);
        ELSIF v_src(i).s1q3y IS NULL THEN
          reject_row(v_key, 'MISSING_AGE', 'age is empty');
        ELSIF v_src(i).s1q3y NOT BETWEEN c_min_age AND c_max_age THEN
          reject_row(v_key, 'BAD_AGE', 'age=' || v_src(i).s1q3y);
        ELSIF NOT v_edu.EXISTS(v_level) THEN
          reject_row(v_key, 'BAD_EDUCATION', 's4aq2=' || v_src(i).s4aq2);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).person_id          := v_key;
          v_good(n).household_id       := v_hkey;
          v_good(n).age                := v_src(i).s1q3y;
          v_good(n).sex                := CASE v_src(i).s1q1 WHEN 1 THEN 'MALE' ELSE 'FEMALE' END;
          v_good(n).education_level_id := v_level;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO person_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('PERSON LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20103, 'Person load failed: ' || SQLERRM);
  END load_persons;

  ---------------------------------------------------------------------------
  -- Run everything in the right order (parents before children)
  ---------------------------------------------------------------------------
  PROCEDURE run_all IS
  BEGIN
    load_households;
    load_poverty;
    load_services;
    load_persons;
  END run_all;

  -- Empty the loaded tables (children first). Staging and lookup tables stay.
  PROCEDURE clear_loaded_data IS
  BEGIN
    DELETE FROM poverty_alert;
    DELETE FROM poverty_prediction;
    DELETE FROM household_service;
    DELETE FROM household_poverty_clean;
    DELETE FROM person_clean;
    DELETE FROM household_clean;
    DELETE FROM load_reject;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Loaded data cleared. Staging and lookup tables were not touched.');
  END clear_loaded_data;

END pkg_load;

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "EICV7"."PKG_LOAD" AS

  -- Rule limits: change a value here to change the rule everywhere
  c_batch_size  CONSTANT PLS_INTEGER := 1000;
  c_min_hh_size CONSTANT NUMBER := 1;
  c_max_hh_size CONSTANT NUMBER := 20;
  c_min_age     CONSTANT NUMBER := 0;
  c_max_age     CONSTANT NUMBER := 110;

  TYPE t_text_tab  IS TABLE OF VARCHAR2(1000) INDEX BY PLS_INTEGER;
  TYPE t_flag_num  IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  TYPE t_flag_txt  IS TABLE OF BOOLEAN INDEX BY VARCHAR2(40);
  TYPE t_count_tab IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(40);

  -- Shared state for the current load run
  g_rej_source VARCHAR2(40);
  g_rej_key    t_text_tab;
  g_rej_reason t_text_tab;
  g_rej_raw    t_text_tab;
  g_reason_cnt t_count_tab;
  g_read       PLS_INTEGER;
  g_loaded     PLS_INTEGER;
  g_rejected   PLS_INTEGER;

  -- Reset the counters and rejected-row lists before each load
  PROCEDURE start_run(p_source IN VARCHAR2) IS
  BEGIN
    g_rej_source := p_source;
    g_read := 0;
    g_loaded := 0;
    g_rejected := 0;
    g_rej_key.DELETE;
    g_rej_reason.DELETE;
    g_rej_raw.DELETE;
    g_reason_cnt.DELETE;
  END start_run;

  -- Remember one rejected row and count its reason
  PROCEDURE reject_row(p_key IN VARCHAR2, p_reason IN VARCHAR2, p_raw IN VARCHAR2) IS
    k PLS_INTEGER := g_rej_key.COUNT + 1;
  BEGIN
    g_rej_key(k)    := p_key;
    g_rej_reason(k) := p_reason;
    g_rej_raw(k)    := p_raw;
    IF g_reason_cnt.EXISTS(p_reason) THEN
      g_reason_cnt(p_reason) := g_reason_cnt(p_reason) + 1;
    ELSE
      g_reason_cnt(p_reason) := 1;
    END IF;
  END reject_row;

  -- Write all remembered rejected rows into LOAD_REJECT in one go
  PROCEDURE flush_rejects IS
  BEGIN
    IF g_rej_key.COUNT > 0 THEN
      FORALL i IN 1 .. g_rej_key.COUNT
        INSERT INTO load_reject (source_table, record_key, reason, raw_data)
        VALUES (g_rej_source, g_rej_key(i), g_rej_reason(i), g_rej_raw(i));
      g_rejected := g_rejected + g_rej_key.COUNT;
      g_rej_key.DELETE;
      g_rej_reason.DELETE;
      g_rej_raw.DELETE;
    END IF;
  END flush_rejects;

  PROCEDURE print_report(p_title IN VARCHAR2) IS
    v_reason VARCHAR2(40);
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- ' || p_title || ' ---');
    DBMS_OUTPUT.PUT_LINE('Rows read ......... ' || g_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded ....... ' || g_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected ..... ' || g_rejected);
    v_reason := g_reason_cnt.FIRST;
    WHILE v_reason IS NOT NULL LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || v_reason || ' ........ ' || g_reason_cnt(v_reason));
      v_reason := g_reason_cnt.NEXT(v_reason);
    END LOOP;
  END print_report;

  ---------------------------------------------------------------------------
  -- 1. HOUSEHOLDS
  ---------------------------------------------------------------------------
  PROCEDURE load_households IS
    CURSOR c_src IS
      SELECT hhid, district, ur, member FROM eicv7_poverty ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src      t_src_tab;
    v_good     t_row_tab;
    v_district t_flag_num;
    v_area     t_flag_num;
    v_seen     t_flag_txt;
    v_key      VARCHAR2(40);
    n          PLS_INTEGER;
  BEGIN
    start_run('EICV7_POVERTY');
    FOR d IN (SELECT district_id FROM district) LOOP
      v_district(d.district_id) := TRUE;
    END LOOP;
    FOR a IN (SELECT area_type_id FROM area_type) LOOP
      v_area(a.area_type_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).member IS NULL
              OR v_src(i).member NOT BETWEEN c_min_hh_size AND c_max_hh_size THEN
          reject_row(v_key, 'BAD_HH_SIZE', 'member=' || v_src(i).member);
        ELSIF v_src(i).district IS NULL OR NOT v_district.EXISTS(v_src(i).district) THEN
          reject_row(v_key, 'UNKNOWN_DISTRICT', 'district=' || v_src(i).district);
        ELSIF v_src(i).ur IS NULL OR NOT v_area.EXISTS(v_src(i).ur) THEN
          reject_row(v_key, 'UNKNOWN_AREA', 'ur=' || v_src(i).ur);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).household_id := v_key;
          v_good(n).district_id  := v_src(i).district;
          v_good(n).area_type_id := v_src(i).ur;
          v_good(n).hh_size      := v_src(i).member;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('HOUSEHOLD LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20100, 'Household load failed: ' || SQLERRM);
  END load_households;

  ---------------------------------------------------------------------------
  -- 2. POVERTY STATUS
  ---------------------------------------------------------------------------
  PROCEDURE load_poverty IS
    CURSOR c_src IS
      SELECT hhid, poverty, sol_jan, quintile FROM eicv7_poverty ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_poverty_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src    t_src_tab;
    v_good   t_row_tab;
    v_hh     t_flag_txt;
    v_seen   t_flag_txt;
    v_key    VARCHAR2(40);
    v_status VARCHAR2(20);
    n        PLS_INTEGER;
  BEGIN
    start_run('EICV7_POVERTY');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_key) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_key);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).poverty IS NULL OR v_src(i).poverty NOT IN (1, 2, 3) THEN
          reject_row(v_key, 'BAD_POVERTY_CODE', 'poverty=' || v_src(i).poverty);
        ELSIF v_src(i).sol_jan IS NULL OR v_src(i).sol_jan < 0 THEN
          reject_row(v_key, 'BAD_CONSUMPTION', 'sol_jan=' || v_src(i).sol_jan);
        ELSIF v_src(i).quintile IS NULL OR v_src(i).quintile NOT BETWEEN 1 AND 5 THEN
          reject_row(v_key, 'BAD_QUINTILE', 'quintile=' || v_src(i).quintile);
        ELSE
          v_status := CASE v_src(i).poverty
                        WHEN 1 THEN 'EXTREME_POOR'
                        WHEN 2 THEN 'POOR'
                        ELSE 'NON_POOR'
                      END;
          -- Rule: the status must agree with the poverty lines
          IF eicv7_classify_poverty(v_src(i).sol_jan) <> v_status THEN
            reject_row(v_key, 'STATUS_MISMATCH',
                       'poverty=' || v_src(i).poverty || ' sol_jan=' || v_src(i).sol_jan);
          ELSE
            v_seen(v_key) := TRUE;
            n := v_good.COUNT + 1;
            v_good(n).household_id   := v_key;
            v_good(n).poverty_status := v_status;
            v_good(n).consumption    := v_src(i).sol_jan;
            v_good(n).quintile       := v_src(i).quintile;
          END IF;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_poverty_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('POVERTY LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20101, 'Poverty load failed: ' || SQLERRM);
  END load_poverty;

  ---------------------------------------------------------------------------
  -- 3. SERVICES (water and lighting)
  ---------------------------------------------------------------------------
  PROCEDURE load_services IS
    CURSOR c_src IS
      SELECT hhid, s5cq3, s5cq16 FROM eicv7_household ORDER BY hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF household_service%ROWTYPE INDEX BY PLS_INTEGER;
    v_src   t_src_tab;
    v_good  t_row_tab;
    v_hh    t_flag_txt;
    v_seen  t_flag_txt;
    v_water t_flag_num;
    v_elec  t_flag_num;
    v_key   VARCHAR2(40);
    n       PLS_INTEGER;
  BEGIN
    start_run('EICV7_HOUSEHOLD');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;
    FOR w IN (SELECT water_source_id FROM water_source) LOOP
      v_water(w.water_source_id) := TRUE;
    END LOOP;
    FOR e IN (SELECT electricity_type_id FROM electricity_type) LOOP
      v_elec(e.electricity_type_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_key  := TO_CHAR(v_src(i).hhid);

        IF v_src(i).hhid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_key) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_key);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'hhid=' || v_key);
        ELSIF v_src(i).s5cq3 IS NULL OR NOT v_water.EXISTS(v_src(i).s5cq3) THEN
          reject_row(v_key, 'UNKNOWN_WATER', 's5cq3=' || v_src(i).s5cq3);
        ELSIF v_src(i).s5cq16 IS NULL OR NOT v_elec.EXISTS(v_src(i).s5cq16) THEN
          reject_row(v_key, 'UNKNOWN_LIGHTING', 's5cq16=' || v_src(i).s5cq16);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).household_id        := v_key;
          v_good(n).water_source_id     := v_src(i).s5cq3;
          v_good(n).electricity_type_id := v_src(i).s5cq16;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO household_service VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('SERVICES LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20102, 'Services load failed: ' || SQLERRM);
  END load_services;

  ---------------------------------------------------------------------------
  -- 4. PERSONS
  ---------------------------------------------------------------------------
  PROCEDURE load_persons IS
    CURSOR c_src IS
      SELECT hhid, pid, s1q1, s1q3y, s4aq2 FROM eicv7_person ORDER BY hhid, pid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    TYPE t_row_tab IS TABLE OF person_clean%ROWTYPE INDEX BY PLS_INTEGER;
    v_src  t_src_tab;
    v_good t_row_tab;
    v_hh   t_flag_txt;
    v_seen t_flag_txt;
    v_edu  t_flag_num;
    v_key  VARCHAR2(40);
    v_hkey VARCHAR2(40);
    v_level NUMBER;
    n      PLS_INTEGER;
  BEGIN
    start_run('EICV7_PERSON');
    FOR h IN (SELECT household_id FROM household_clean) LOOP
      v_hh(h.household_id) := TRUE;
    END LOOP;
    FOR e IN (SELECT education_level_id FROM education_level) LOOP
      v_edu(e.education_level_id) := TRUE;
    END LOOP;

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO v_src LIMIT c_batch_size;
      EXIT WHEN v_src.COUNT = 0;
      v_good.DELETE;

      FOR i IN 1 .. v_src.COUNT LOOP
        g_read := g_read + 1;
        v_hkey := TO_CHAR(v_src(i).hhid);
        v_key  := TO_CHAR(v_src(i).hhid) || '-' || TO_CHAR(v_src(i).pid);
        -- Rule: a missing education level means the person never attended school
        v_level := NVL(v_src(i).s4aq2, 0);

        IF v_src(i).hhid IS NULL OR v_src(i).pid IS NULL THEN
          reject_row(NULL, 'MISSING_ID', 'row ' || g_read);
        ELSIF NOT v_hh.EXISTS(v_hkey) THEN
          reject_row(v_key, 'NO_HOUSEHOLD', 'hhid=' || v_hkey);
        ELSIF v_seen.EXISTS(v_key) THEN
          reject_row(v_key, 'DUPLICATE_ROW', 'person=' || v_key);
        ELSIF v_src(i).s1q1 IS NULL OR v_src(i).s1q1 NOT IN (1, 2) THEN
          reject_row(v_key, 'BAD_SEX', 's1q1=' || v_src(i).s1q1);
        ELSIF v_src(i).s1q3y IS NULL THEN
          reject_row(v_key, 'MISSING_AGE', 'age is empty');
        ELSIF v_src(i).s1q3y NOT BETWEEN c_min_age AND c_max_age THEN
          reject_row(v_key, 'BAD_AGE', 'age=' || v_src(i).s1q3y);
        ELSIF NOT v_edu.EXISTS(v_level) THEN
          reject_row(v_key, 'BAD_EDUCATION', 's4aq2=' || v_src(i).s4aq2);
        ELSE
          v_seen(v_key) := TRUE;
          n := v_good.COUNT + 1;
          v_good(n).person_id          := v_key;
          v_good(n).household_id       := v_hkey;
          v_good(n).age                := v_src(i).s1q3y;
          v_good(n).sex                := CASE v_src(i).s1q1 WHEN 1 THEN 'MALE' ELSE 'FEMALE' END;
          v_good(n).education_level_id := v_level;
        END IF;
      END LOOP;

      IF v_good.COUNT > 0 THEN
        FORALL i IN 1 .. v_good.COUNT
          INSERT INTO person_clean VALUES v_good(i);
        g_loaded := g_loaded + v_good.COUNT;
      END IF;
      flush_rejects;
    END LOOP;
    CLOSE c_src;
    COMMIT;
    print_report('PERSON LOAD REPORT');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20103, 'Person load failed: ' || SQLERRM);
  END load_persons;

  ---------------------------------------------------------------------------
  -- Run everything in the right order (parents before children)
  ---------------------------------------------------------------------------
  PROCEDURE run_all IS
  BEGIN
    load_households;
    load_poverty;
    load_services;
    load_persons;
  END run_all;

  -- Empty the loaded tables (children first). Staging and lookup tables stay.
  PROCEDURE clear_loaded_data IS
  BEGIN
    DELETE FROM poverty_alert;
    DELETE FROM poverty_prediction;
    DELETE FROM household_service;
    DELETE FROM household_poverty_clean;
    DELETE FROM person_clean;
    DELETE FROM household_clean;
    DELETE FROM load_reject;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Loaded data cleared. Staging and lookup tables were not touched.');
  END clear_loaded_data;

END pkg_load;
