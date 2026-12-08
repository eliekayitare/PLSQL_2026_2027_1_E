-- PKG_IMPORT: moves EICV7 data from the staging zone (external tables STG_*) into
-- the curated tables. Every row is validated in PL/SQL:
--   valid            -> inserted (BULK COLLECT reads 1000 rows at a time, FORALL inserts them)
--   fixable value    -> that value is set to NULL, the row is loaded, REJECTED_RECORD says CORRECTED
--   invalid row      -> not loaded, REJECTED_RECORD says REJECTED with the reason
-- Each call is one IMPORT_RUN with its counts. Cleaning decisions: docs/data_quality.md.
-- Owner: URUGO (the data owner). URUGO_API never reads the staging zone.

CREATE OR REPLACE PACKAGE pkg_import AS
  c_batch_size CONSTANT PLS_INTEGER := 1000;


  c_eicv7_year CONSTANT PLS_INTEGER := 2024;     -- EICV7 ran Oct 2023 - Oct 2024; support = last 12 months

  PROCEDURE load_households (p_run_id OUT NUMBER);
  PROCEDURE load_members    (p_run_id OUT NUMBER);
  PROCEDURE load_services   (p_run_id OUT NUMBER);
  PROCEDURE load_support    (p_run_id OUT NUMBER);
  PROCEDURE load_all;                            -- the four loads, in order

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

  -- shared by the loaders below: source line and key of each row in a FORALL batch
  TYPE t_int_tab IS TABLE OF PLS_INTEGER   INDEX BY PLS_INTEGER;
  TYPE t_key_tab IS TABLE OF VARCHAR2(40)  INDEX BY PLS_INTEGER;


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
    -- a rejected row has one issue; a corrected row can have several, so the
    -- loaders count corrected ROWS themselves (rows_corrected = rows, not issues)
    IF p_action = 'REJECTED' THEN g_rejected := g_rejected + 1; END IF;
  END log_issue;

  -- Log the rows a FORALL ... SAVE EXCEPTIONS refused. The caller copies
  -- SQL%BULK_EXCEPTIONS into p_err_index / p_err_code first, because the INSERT
  -- in log_issue would overwrite SQL%BULK_EXCEPTIONS.
  PROCEDURE log_bulk_errors (p_run_id NUMBER, p_file VARCHAR2,
                             p_err_index t_int_tab, p_err_code t_int_tab,
                             p_rows t_int_tab, p_keys t_key_tab) IS
  BEGIN
    FOR j IN 1 .. p_err_index.COUNT LOOP
      log_issue(p_run_id, p_file, p_rows(p_err_index(j)), p_keys(p_err_index(j)),
                NULL, NULL, 'DB_ERROR', SQLERRM(-p_err_code(j)), 'REJECTED');
    END LOOP;
  END log_bulk_errors;

  -- A load needs its households first and must not run twice.
  PROCEDURE check_ready (p_table VARCHAR2) IS
    l_rows PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_rows FROM household;
    IF l_rows = 0 THEN
      RAISE_APPLICATION_ERROR(-20202, 'No households loaded. Run pkg_import.load_households first.');
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_table) INTO l_rows;
    IF l_rows > 0 THEN
      RAISE_APPLICATION_ERROR(-20201, p_table || ' is already loaded (' || l_rows
        || ' rows). Run pkg_import.reset_loaded_data first.');
    END IF;
  END check_ready;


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
            g_corrected := g_corrected + 1;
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

  ---------------------------------------------------------------- members
  -- Washington Group disability rule: "a lot of difficulty" (3) or "cannot do at all" (4)
  -- in any of the six domains = Y; all answered with 1 or 2 = N; nothing answered = NULL.
  FUNCTION disability_flag (p1 VARCHAR2, p2 VARCHAR2, p3 VARCHAR2,
                            p4 VARCHAR2, p5 VARCHAR2, p6 VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF '3' IN (p1, p2, p3, p4, p5, p6) OR '4' IN (p1, p2, p3, p4, p5, p6) THEN RETURN 'Y'; END IF;
    IF COALESCE(p1, p2, p3, p4, p5, p6) IS NOT NULL THEN RETURN 'N'; END IF;
    RETURN NULL;
  END disability_flag;

  PROCEDURE load_members (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(40) := 'eicv7_person.csv';

    CURSOR c_src IS
      SELECT p.source_row, p.hhid, h.household_id, p.pid, p.s1q1, p.s1q2, p.s1q3y,
             p.s3q2, p.s3q7, p.s3q8, p.s3q9, p.s3q10, p.s3q11, p.s3q12, p.s4aq7
        FROM stg_person p
        LEFT JOIN household h ON h.eicv_hhid = p.hhid
       ORDER BY p.source_row;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_mem IS RECORD (
      household_id household_member.household_id%TYPE,
      eicv_pid     household_member.eicv_pid%TYPE,
      sex          household_member.sex%TYPE,
      age          household_member.age%TYPE,
      relation     household_member.relation_to_head%TYPE,
      insurance    household_member.has_health_insurance%TYPE,
      disability   household_member.has_disability%TYPE,
      school       household_member.attends_school%TYPE);
    TYPE t_mem_tab IS TABLE OF t_mem INDEX BY PLS_INTEGER;
    l_mem  t_mem_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;

    l_reason VARCHAR2(300);
    l_column VARCHAR2(30);
    l_value  VARCHAR2(40);
    l_age    NUMBER;
    l_n      PLS_INTEGER;
  BEGIN
    check_ready('HOUSEHOLD_MEMBER');
    p_run_id := start_run(c_file);

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_mem.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        -- 1. row rules
        l_reason := NULL;
        IF l_src(i).household_id IS NULL THEN
          l_column := 'hhid'; l_value := l_src(i).hhid; l_reason := 'Household not loaded (unknown or rejected)';
        ELSIF NVL(to_num(l_src(i).pid), 0) NOT BETWEEN 1 AND 999 THEN
          l_column := 'pid';  l_value := l_src(i).pid;  l_reason := 'Person id must be 1 to 999';
        ELSIF NVL(l_src(i).s1q1, '-') NOT IN ('1', '2') THEN
          l_column := 's1q1'; l_value := l_src(i).s1q1; l_reason := 'Sex code must be 1 or 2';
        END IF;

        IF l_reason IS NOT NULL THEN
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid,
                    l_column, l_value, CASE WHEN l_column = 'hhid' THEN 'NO_HH' ELSE 'BAD_VALUE' END,
                    l_reason, 'REJECTED');
        ELSE
          -- 2. value rules: an impossible age becomes NULL, the person is kept
          l_age := to_num(l_src(i).s1q3y);
          IF l_src(i).s1q3y IS NOT NULL AND NVL(l_age, -1) NOT BETWEEN 0 AND 120 THEN
            log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 's1q3y',
                      l_src(i).s1q3y, 'RANGE', 'Age not 0-120: set to NULL', 'CORRECTED');
            l_age := NULL;
            g_corrected := g_corrected + 1;
          END IF;

          -- 3. convert codes
          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid || '/' || l_src(i).pid;
          l_mem(l_n).household_id := l_src(i).household_id;
          l_mem(l_n).eicv_pid     := to_num(l_src(i).pid);
          l_mem(l_n).sex          := CASE l_src(i).s1q1 WHEN '1' THEN 'M' ELSE 'F' END;
          l_mem(l_n).age          := l_age;
          l_mem(l_n).relation     := to_num(l_src(i).s1q2);
          l_mem(l_n).insurance    := CASE l_src(i).s3q2 WHEN '1' THEN 'Y' WHEN '2' THEN 'N' END;  -- 3 = don't know
          l_mem(l_n).disability   := disability_flag(l_src(i).s3q7, l_src(i).s3q8, l_src(i).s3q9,
                                                     l_src(i).s3q10, l_src(i).s3q11, l_src(i).s3q12);
          l_mem(l_n).school       := CASE l_src(i).s4aq7 WHEN '1' THEN 'Y' WHEN '2' THEN 'N' END;
        END IF;
      END LOOP;

      -- 4. bulk insert
      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO household_member (household_id, eicv_pid, sex, age, relation_to_head,
                                          has_health_insurance, has_disability, attends_school)
            VALUES (l_mem(i).household_id, l_mem(i).eicv_pid, l_mem(i).sex, l_mem(i).age,
                    l_mem(i).relation, l_mem(i).insurance, l_mem(i).disability, l_mem(i).school);
          g_loaded := g_loaded + SQL%ROWCOUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            g_loaded := g_loaded + SQL%ROWCOUNT;
            l_err_index.DELETE; l_err_code.DELETE;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_index(j) := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_err_code(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            log_bulk_errors(p_run_id, c_file, l_err_index, l_err_code, l_rows, l_keys);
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
  END load_members;

  ---------------------------------------------------------------- services
  PROCEDURE load_services (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(40) := 'eicv7_services.csv';

    CURSOR c_src IS
      SELECT s.source_row, s.hhid, h.household_id, s.s5fq0, c.service_category_id,
             s.s5fq1, s.s5fq3a, s.s5fq3b, s.s5fq4, s.s5fq6
        FROM stg_services s
        LEFT JOIN household h        ON h.eicv_hhid = s.hhid
        LEFT JOIN service_category c ON c.eicv_service_code = TO_NUMBER(s.s5fq0 DEFAULT NULL ON CONVERSION ERROR)
       ORDER BY s.source_row;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_acc IS RECORD (
      household_id service_access.household_id%TYPE,
      category_id  service_access.service_category_id%TYPE,
      minutes      service_access.minutes_to_service%TYPE,
      km           service_access.distance_km%TYPE,
      frequency    service_access.use_frequency%TYPE,
      satisfied    service_access.satisfied%TYPE);
    TYPE t_acc_tab IS TABLE OF t_acc INDEX BY PLS_INTEGER;
    l_acc  t_acc_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;

    l_reason  VARCHAR2(300);
    l_column  VARCHAR2(30);
    l_value   VARCHAR2(40);
    l_minutes NUMBER;
    l_km      NUMBER;
    l_fixed   BOOLEAN;
    l_n       PLS_INTEGER;
  BEGIN
    check_ready('SERVICE_ACCESS');
    p_run_id := start_run(c_file);

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_acc.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        -- 1. row rules
        l_reason := NULL;
        IF l_src(i).household_id IS NULL THEN
          l_column := 'hhid';  l_value := l_src(i).hhid;  l_reason := 'Household not loaded (unknown or rejected)';
        ELSIF l_src(i).service_category_id IS NULL THEN
          l_column := 's5fq0'; l_value := l_src(i).s5fq0; l_reason := 'Service code not in SERVICE_CATEGORY';
        END IF;

        IF l_reason IS NOT NULL THEN
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, l_column, l_value,
                    CASE WHEN l_column = 'hhid' THEN 'NO_HH' ELSE 'BAD_CODE' END, l_reason, 'REJECTED');
        ELSE
          -- 2. value rules
          l_fixed := FALSE;
          -- D2: no hours and no minutes = service not used -> NULL, never 0
          IF l_src(i).s5fq3a IS NULL AND l_src(i).s5fq3b IS NULL THEN
            l_minutes := NULL;
          ELSE
            l_minutes := NVL(to_num(l_src(i).s5fq3a), 0) * 60 + NVL(to_num(l_src(i).s5fq3b), 0);
          END IF;
          -- D3: above 10 hours -> NULL
          IF l_minutes NOT BETWEEN 0 AND 600 THEN
            log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 's5fq3a/s5fq3b',
                      l_src(i).s5fq3a || 'h ' || l_src(i).s5fq3b || 'min', 'RANGE',
                      'Travel time above 10 hours: set to NULL', 'CORRECTED');
            l_minutes := NULL;
            l_fixed := TRUE;
          END IF;
          -- D3: distance in metres -> km; above 50 km -> NULL
          l_km := to_num(l_src(i).s5fq4) / 1000;
          IF l_km NOT BETWEEN 0 AND 50 THEN
            log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 's5fq4',
                      l_src(i).s5fq4, 'RANGE', 'Distance above 50 km: set to NULL', 'CORRECTED');
            l_km := NULL;
            l_fixed := TRUE;
          END IF;
          IF l_fixed THEN g_corrected := g_corrected + 1; END IF;

          -- 3. convert codes
          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid || '/' || l_src(i).s5fq0;
          l_acc(l_n).household_id := l_src(i).household_id;
          l_acc(l_n).category_id  := l_src(i).service_category_id;
          l_acc(l_n).minutes      := l_minutes;
          l_acc(l_n).km           := ROUND(l_km, 2);
          l_acc(l_n).frequency    := CASE WHEN l_src(i).s5fq1 IN ('1','2','3','4','5')
                                          THEN to_num(l_src(i).s5fq1) END;
          l_acc(l_n).satisfied    := CASE l_src(i).s5fq6 WHEN '1' THEN 'Y' WHEN '2' THEN 'N' END;
        END IF;
      END LOOP;

      -- 4. bulk insert
      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO service_access (household_id, service_category_id, minutes_to_service,
                                        distance_km, use_frequency, satisfied)
            VALUES (l_acc(i).household_id, l_acc(i).category_id, l_acc(i).minutes,
                    l_acc(i).km, l_acc(i).frequency, l_acc(i).satisfied);
          g_loaded := g_loaded + SQL%ROWCOUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            g_loaded := g_loaded + SQL%ROWCOUNT;
            l_err_index.DELETE; l_err_code.DELETE;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_index(j) := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_err_code(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            log_bulk_errors(p_run_id, c_file, l_err_index, l_err_code, l_rows, l_keys);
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
  END load_services;

  ---------------------------------------------------------------- programme support
  -- The five EICV7 support files (S9D1-S9D5) become one row per household, programme
  -- and year. Only beneficiary rows are read (flag = 1; for VUP_FS: loan approved).
  PROCEDURE load_support (p_run_id OUT NUMBER) IS
    CURSOR c_src IS
      WITH src AS (
        SELECT 'VUP_DS' program_code, 'eicv7_vup_ds.csv' file_name, source_row, hhid,
               s9d1q4 amount_text
          FROM stg_vup_ds  WHERE s9d1q2 = '1'
        UNION ALL
        SELECT 'VUP_CPW', 'eicv7_vup_cpw.csv', source_row, hhid, s9d2q11
          FROM stg_vup_cpw WHERE s9d2q1 = '1'
        UNION ALL
        SELECT 'VUP_EPW', 'eicv7_vup_epw.csv', source_row, hhid, s9d3q10
          FROM stg_vup_epw WHERE s9d3q1 = '1'
        UNION ALL
        -- NSDS is paid per quarter: the year's amount is the sum of the four quarters
        SELECT 'NSDS', 'eicv7_nsds.csv', source_row, hhid,
               CASE WHEN COALESCE(s9d4q8a, s9d4q8b, s9d4q8c, s9d4q8d) IS NOT NULL THEN
                 TO_CHAR(NVL(TO_NUMBER(s9d4q8a DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8b DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8c DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8d DEFAULT NULL ON CONVERSION ERROR), 0))
               END
          FROM stg_nsds    WHERE s9d4q1 = '1'
        UNION ALL
        SELECT 'VUP_FS', 'eicv7_vup_fs.csv', source_row, hhid, s9d5q4
          FROM stg_vup_fs  WHERE s9d5q2 = '1'
      )
      SELECT s.program_code, s.file_name, s.source_row, s.hhid, s.amount_text,
             h.household_id, g.program_id,
             -- D1: number the rows of the same household inside one programme
             ROW_NUMBER() OVER (PARTITION BY s.program_code, s.hhid ORDER BY s.source_row) AS nth
        FROM src s
        LEFT JOIN household h          ON h.eicv_hhid = s.hhid
        LEFT JOIN government_program g ON g.code = s.program_code
       ORDER BY s.program_code, s.source_row;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_sup IS RECORD (
      household_id beneficiary_support.household_id%TYPE,
      program_id   beneficiary_support.program_id%TYPE,
      amount       beneficiary_support.amount_rwf%TYPE);
    TYPE t_sup_tab IS TABLE OF t_sup INDEX BY PLS_INTEGER;
    l_sup  t_sup_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;

    l_amount NUMBER;
    l_n      PLS_INTEGER;
  BEGIN
    check_ready('BENEFICIARY_SUPPORT');
    p_run_id := start_run('eicv7_vup_ds/cpw/epw/nsds/fs.csv (S9D1-S9D5)');

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_sup.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        -- 1. row rules
        IF l_src(i).household_id IS NULL THEN
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'hhid',
                    l_src(i).hhid, 'NO_HH', 'Household not loaded (unknown or rejected)', 'REJECTED');
        ELSIF l_src(i).program_id IS NULL THEN
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, NULL,
                    l_src(i).program_code, 'BAD_CODE', 'Programme not in GOVERNMENT_PROGRAM', 'REJECTED');
        ELSIF l_src(i).nth > 1 THEN
          -- D1 (option B): first row of the household is loaded, the next ones are rejected
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'amount',
                    l_src(i).amount_text, 'DUP_HH',
                    'Another member of this household already receives ' || l_src(i).program_code
                    || ': one record per household, programme and year (R2, decision D1)', 'REJECTED');
        ELSE
          -- 2. value rules: an amount that is not a number or is negative becomes NULL
          l_amount := to_num(l_src(i).amount_text);
          IF l_src(i).amount_text IS NOT NULL AND NVL(l_amount, -1) < 0 THEN
            log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'amount',
                      l_src(i).amount_text, 'RANGE', 'Amount not a positive number: set to NULL', 'CORRECTED');
            l_amount := NULL;
            g_corrected := g_corrected + 1;
          END IF;

          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid || '/' || l_src(i).program_code;
          l_sup(l_n).household_id := l_src(i).household_id;
          l_sup(l_n).program_id   := l_src(i).program_id;
          l_sup(l_n).amount       := l_amount;
        END IF;
      END LOOP;

      -- 3. bulk insert (the unique key of R2 would also stop a second row)
      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO beneficiary_support (household_id, program_id, period_year, amount_rwf)
            VALUES (l_sup(i).household_id, l_sup(i).program_id, c_eicv7_year, l_sup(i).amount);
          g_loaded := g_loaded + SQL%ROWCOUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            g_loaded := g_loaded + SQL%ROWCOUNT;
            l_err_index.DELETE; l_err_code.DELETE;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_index(j) := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_err_code(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            log_bulk_errors(p_run_id, 'S9D1-S9D5', l_err_index, l_err_code, l_rows, l_keys);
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
  END load_support;

  ---------------------------------------------------------------- all
  PROCEDURE load_all IS
    l_run_id NUMBER;
  BEGIN
    load_households(l_run_id); DBMS_OUTPUT.PUT_LINE('households: run ' || l_run_id);
    load_members(l_run_id);    DBMS_OUTPUT.PUT_LINE('members:    run ' || l_run_id);
    load_services(l_run_id);   DBMS_OUTPUT.PUT_LINE('services:   run ' || l_run_id);
    load_support(l_run_id);    DBMS_OUTPUT.PUT_LINE('support:    run ' || l_run_id);
  END load_all;

  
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
