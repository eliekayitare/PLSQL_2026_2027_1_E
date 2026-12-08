-- PKG_IMPORT: moves EICV7 data from the staging zone (external tables STG_*) into
-- the curated tables. Every row is validated in PL/SQL:
--   valid            -> inserted (BULK COLLECT reads 1000 rows at a time, FORALL inserts them)
--   fixable value    -> that value is set to NULL, the row is loaded, REJECTED_RECORD says CORRECTED
--   invalid row      -> not loaded, REJECTED_RECORD says REJECTED with the reason
-- Each call is one IMPORT_RUN with its counts. Cleaning decisions: docs/data_quality.md.
-- Owner: URUGO (the data owner). URUGO_API never reads the staging zone.

CREATE OR REPLACE PACKAGE pkg_import AS
  c_batch_size CONSTANT PLS_INTEGER := 1000;


  PROCEDURE load_households (p_run_id OUT NUMBER);

 
  PROCEDURE reset_loaded_data;
END pkg_import;
/

CREATE OR REPLACE PACKAGE BODY pkg_import AS

  e_bulk_errors EXCEPTION;                       -- raised by FORALL ... SAVE EXCEPTIONS
  PRAGMA EXCEPTION_INIT (e_bulk_errors, -24381);

  -- counters of the current run
  g_read      PLS_INTEGER;
  g_loaded    PLS_INTEGER;
  g_corrected PLS_INTEGER;
  g_rejected  PLS_INTEGER;


  FUNCTION start_run (p_source VARCHAR2) RETURN NUMBER IS
    l_run_id import_run.run_id%TYPE;
  BEGIN
    g_read := 0; g_loaded := 0; g_corrected := 0; g_rejected := 0;
    INSERT INTO import_run (source_file, started_by)
    VALUES (p_source, SYS_CONTEXT('USERENV', 'SESSION_USER'))
    RETURNING run_id INTO l_run_id;
    COMMIT;                                      
    RETURN l_run_id;
  END start_run;

  PROCEDURE finish_run (p_run_id NUMBER, p_status VARCHAR2) IS
  BEGIN
    UPDATE import_run
       SET finished_at = SYSTIMESTAMP, status = p_status,
           rows_read = g_read, rows_loaded = g_loaded,
           rows_corrected = g_corrected, rows_rejected = g_rejected
     WHERE run_id = p_run_id;
    COMMIT;
  END finish_run;

  PROCEDURE log_issue (p_run_id NUMBER, p_file VARCHAR2, p_row NUMBER, p_key VARCHAR2,
                       p_column VARCHAR2, p_value VARCHAR2, p_code VARCHAR2,
                       p_text VARCHAR2, p_action VARCHAR2) IS
  BEGIN
    INSERT INTO rejected_record (run_id, source_file, source_row, source_key, column_name,
                                 raw_value, reason_code, reason_text, action)
    VALUES (p_run_id, p_file, p_row, p_key, p_column, SUBSTR(p_value, 1, 400),
            p_code, SUBSTR(p_text, 1, 300), p_action);
    IF p_action = 'REJECTED' THEN g_rejected := g_rejected + 1;
    ELSE g_corrected := g_corrected + 1;
    END IF;
  END log_issue;


  FUNCTION to_num (p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(p_text DEFAULT NULL ON CONVERSION ERROR);
  END to_num;

  
  PROCEDURE load_households (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(40) := 'eicv7_poverty.csv';

    CURSOR c_src IS
      SELECT p.source_row, p.hhid, p.district, l.location_id, p.ur, p.weight, p.member,
             p.ae, p.cons1, p.cons1ae, p.quintile, p.poverty,
             h.s5cq1, h.s5cq2b, h.s5cq14, h.s5cq20a, h.s5cq25
        FROM stg_poverty p
        LEFT JOIN stg_household h ON h.hhid = p.hhid
        LEFT JOIN location l      ON l.location_type = 'DISTRICT'
                                 AND l.location_code = TO_NUMBER(p.district DEFAULT NULL ON CONVERSION ERROR)
       ORDER BY p.source_row;

    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_hh IS RECORD (
      eicv_hhid household.eicv_hhid%TYPE,       location_id household.location_id%TYPE,
      urban_rural household.urban_rural%TYPE,   weight household.weight%TYPE,
      hh_size household.hh_size%TYPE,           adult_equiv household.adult_equiv%TYPE,
      consumption household.consumption%TYPE,   consumption_ae household.consumption_ae%TYPE,
      quintile household.quintile%TYPE,         poverty_status household.poverty_status%TYPE,
      water_source household.water_source%TYPE, water_minutes household.water_minutes%TYPE,
      grid_electricity household.grid_electricity%TYPE,
      has_internet household.has_internet%TYPE, toilet_type household.toilet_type%TYPE,
      is_outlier household.is_outlier%TYPE,     source_row NUMBER);
    TYPE t_hh_tab IS TABLE OF t_hh INDEX BY PLS_INTEGER;
    l_hh t_hh_tab;

    l_outlier_limit NUMBER;
    l_reason        VARCHAR2(300);
    l_column        VARCHAR2(30);
    l_value         VARCHAR2(40);
    l_minutes       NUMBER;
    l_n             PLS_INTEGER;
    l_existing      PLS_INTEGER;

   
    TYPE t_num_tab IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
    l_err_index t_num_tab;
    l_err_code  t_num_tab;
  BEGIN
    SELECT COUNT(*) INTO l_existing FROM household;
    IF l_existing > 0 THEN
      RAISE_APPLICATION_ERROR(-20201, 'Households are already loaded ('
        || l_existing || '). Run pkg_import.reset_loaded_data first.');
    END IF;

    p_run_id := start_run(c_file || ' + eicv7_household.csv');

 
    SELECT q3 + 3 * (q3 - q1) INTO l_outlier_limit
      FROM (SELECT PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR)) q1,
                   PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY TO_NUMBER(cons1ae DEFAULT NULL ON CONVERSION ERROR)) q3
              FROM stg_poverty);

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_hh.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        -- 1. row rules: the first broken rule rejects the row
        l_reason := NULL;
        IF l_src(i).hhid IS NULL THEN
          l_column := 'hhid';     l_value := NULL;               l_reason := 'Household id is missing';
        ELSIF l_src(i).location_id IS NULL THEN
          l_column := 'district'; l_value := l_src(i).district;  l_reason := 'District code is not in LOCATION';
        ELSIF NVL(to_num(l_src(i).weight), 0) <= 0 THEN
          l_column := 'weight';   l_value := l_src(i).weight;    l_reason := 'Weight must be a number above 0';
        ELSIF NVL(to_num(l_src(i).member), 0) NOT BETWEEN 1 AND 30 THEN
          l_column := 'member';   l_value := l_src(i).member;    l_reason := 'Household size must be 1 to 30';
        ELSIF NVL(l_src(i).ur, '-') NOT IN ('1', '2') THEN
          l_column := 'ur';       l_value := l_src(i).ur;        l_reason := 'Urban/rural code must be 1 or 2';
        ELSIF NVL(l_src(i).poverty, '-') NOT IN ('1', '2', '3') THEN
          l_column := 'poverty';  l_value := l_src(i).poverty;   l_reason := 'Poverty code must be 1, 2 or 3';
        ELSIF NVL(to_num(l_src(i).cons1ae), 0) <= 0 THEN
          l_column := 'cons1ae';  l_value := l_src(i).cons1ae;   l_reason := 'Consumption must be a number above 0';
        END IF;

        IF l_reason IS NOT NULL THEN
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid,
                    l_column, l_value, 'BAD_VALUE', l_reason, 'REJECTED');
        ELSE
          -- 2. value rules: D3, a bad optional value becomes NULL, the row is kept
          l_minutes := to_num(l_src(i).s5cq2b);
          IF l_minutes NOT BETWEEN 0 AND 600 THEN
            log_issue(p_run_id, 'eicv7_household.csv', l_src(i).source_row, l_src(i).hhid,
                      's5cq2b', l_src(i).s5cq2b, 'RANGE',
                      'Water trip above 10 hours or negative: set to NULL', 'CORRECTED');
            l_minutes := NULL;
          END IF;

          -- 3. convert codes to UHIS values (docs/data_quality.md, section 3)
          l_n := l_n + 1;
          l_hh(l_n).source_row       := l_src(i).source_row;
          l_hh(l_n).eicv_hhid        := l_src(i).hhid;
          l_hh(l_n).location_id      := l_src(i).location_id;
          l_hh(l_n).urban_rural      := CASE l_src(i).ur WHEN '1' THEN 'URBAN' ELSE 'RURAL' END;
          l_hh(l_n).weight           := to_num(l_src(i).weight);
          l_hh(l_n).hh_size          := to_num(l_src(i).member);
          l_hh(l_n).adult_equiv      := to_num(l_src(i).ae);
          l_hh(l_n).consumption      := to_num(l_src(i).cons1);
          l_hh(l_n).consumption_ae   := to_num(l_src(i).cons1ae);
          l_hh(l_n).quintile         := to_num(l_src(i).quintile);
          l_hh(l_n).poverty_status   := CASE l_src(i).poverty WHEN '1' THEN 'EXTREME_POOR'
                                                              WHEN '2' THEN 'POOR'
                                                              ELSE 'NON_POOR' END;
          l_hh(l_n).water_source     := to_num(l_src(i).s5cq1);
          l_hh(l_n).water_minutes    := l_minutes;
          l_hh(l_n).grid_electricity := CASE WHEN l_src(i).s5cq14 IN ('1', '3') THEN 'Y'
                                             WHEN l_src(i).s5cq14 IN ('2', '4') THEN 'N' END;
          l_hh(l_n).has_internet     := CASE l_src(i).s5cq20a WHEN '1' THEN 'Y' WHEN '2' THEN 'N' END;
          l_hh(l_n).toilet_type      := to_num(l_src(i).s5cq25);
          l_hh(l_n).is_outlier       := CASE WHEN to_num(l_src(i).cons1ae) > l_outlier_limit
                                             THEN 'Y' ELSE 'N' END;
        END IF;
      END LOOP;

      -- 4. one INSERT for the whole batch; a row the database refuses does not stop the others
      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO household (eicv_hhid, location_id, urban_rural, weight, hh_size,
                                   adult_equiv, consumption, consumption_ae, quintile,
                                   poverty_status, water_source, water_minutes,
                                   grid_electricity, has_internet, toilet_type, is_outlier)
            VALUES (l_hh(i).eicv_hhid, l_hh(i).location_id, l_hh(i).urban_rural,
                    l_hh(i).weight, l_hh(i).hh_size, l_hh(i).adult_equiv,
                    l_hh(i).consumption, l_hh(i).consumption_ae, l_hh(i).quintile,
                    l_hh(i).poverty_status, l_hh(i).water_source, l_hh(i).water_minutes,
                    l_hh(i).grid_electricity, l_hh(i).has_internet, l_hh(i).toilet_type,
                    l_hh(i).is_outlier);
          g_loaded := g_loaded + SQL%ROWCOUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            g_loaded := g_loaded + SQL%ROWCOUNT;          -- the rows that did go in
            l_err_index.DELETE; l_err_code.DELETE;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_index(j) := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_err_code(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            FOR j IN 1 .. l_err_index.COUNT LOOP          -- e.g. a household id repeated in the file
              log_issue(p_run_id, c_file, l_hh(l_err_index(j)).source_row,
                        l_hh(l_err_index(j)).eicv_hhid, NULL, NULL, 'DB_ERROR',
                        SQLERRM(-l_err_code(j)), 'REJECTED');
            END LOOP;
        END;
      END IF;
    END LOOP;
    CLOSE c_src;

    COMMIT;
    finish_run(p_run_id, 'DONE');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      ROLLBACK;
      IF p_run_id IS NOT NULL THEN finish_run(p_run_id, 'FAILED'); END IF;
      RAISE;
  END load_households;

  
  PROCEDURE reset_loaded_data IS
  BEGIN
    DELETE FROM beneficiary_support;
    DELETE FROM benefit_exception;
    DELETE FROM service_access;
    DELETE FROM vulnerability_assessment;
    DELETE FROM household_asset;
    DELETE FROM household_expenditure;
    DELETE FROM household_income;
    DELETE FROM household_member;
    DELETE FROM household;
    COMMIT;
  END reset_loaded_data;

END pkg_import;
/
SHOW ERRORS PACKAGE BODY pkg_import
