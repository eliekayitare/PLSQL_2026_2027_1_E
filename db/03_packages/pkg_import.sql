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
  PROCEDURE load_income     (p_run_id OUT NUMBER);
  PROCEDURE load_expenditure(p_run_id OUT NUMBER);
  PROCEDURE load_assets     (p_run_id OUT NUMBER);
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
    VALUES (p_source, NVL(pkg_security.current_username, SYS_CONTEXT('USERENV', 'SESSION_USER')))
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
    pkg_audit.log_action('IMPORT_RUN', 'IMPORT_RUN', TO_CHAR(p_run_id), NULL,
                         p_status || ' read=' || g_read || ' loaded=' || g_loaded
                         || ' corrected=' || g_corrected || ' rejected=' || g_rejected);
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

  -- The file an external table reads NOW (lineage follows ALTER TABLE ... LOCATION).
  FUNCTION file_of (p_table VARCHAR2) RETURN VARCHAR2 IS
    l_file user_external_locations.location%TYPE;
  BEGIN
    SELECT location INTO l_file FROM user_external_locations WHERE table_name = p_table;
    RETURN l_file;
  END file_of;

  -- Readable text for an error the database raised inside FORALL.
  -- SQLERRM(-1) alone gives "unique constraint (.) violated", without the name.
  FUNCTION bulk_error_text (p_code PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    IF p_code = 1 THEN
      RETURN 'Duplicate: a row with this key is already loaded (ORA-00001 unique key)';
    END IF;
    RETURN SQLERRM(-p_code);
  END bulk_error_text;

  -- Log the rows a FORALL ... SAVE EXCEPTIONS refused. The caller copies
  -- SQL%BULK_EXCEPTIONS into p_err_index / p_err_code first, because the INSERT
  -- in log_issue would overwrite SQL%BULK_EXCEPTIONS.
  PROCEDURE log_bulk_errors (p_run_id NUMBER, p_file VARCHAR2,
                             p_err_index t_int_tab, p_err_code t_int_tab,
                             p_rows t_int_tab, p_keys t_key_tab) IS
  BEGIN
    FOR j IN 1 .. p_err_index.COUNT LOOP
      log_issue(p_run_id, p_file, p_rows(p_err_index(j)), p_keys(p_err_index(j)),
                NULL, NULL, 'DB_ERROR', bulk_error_text(p_err_code(j)), 'REJECTED');
    END LOOP;
  END log_bulk_errors;

  -- A load needs its households first and must not run twice.
  PROCEDURE check_ready (p_table VARCHAR2) IS
    l_rows PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_rows FROM household;
    IF l_rows = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_no_households);
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_table) INTO l_rows;
    IF l_rows > 0 THEN
      pkg_errors.raise_error(pkg_errors.c_already_loaded, p_table || ': ' || l_rows || ' rows');
    END IF;
  END check_ready;


  FUNCTION to_num (p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(p_text DEFAULT NULL ON CONVERSION ERROR);
  END to_num;

  
  PROCEDURE load_households (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(100) := file_of('STG_POVERTY');

    CURSOR c_src IS
      SELECT p.source_row, p.hhid, p.district, l.location_id, p.ur, p.weight, p.member,
             p.ae, p.cons1, p.cons1ae, p.sol_jan, p.quintile, p.poverty,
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
      real_cons_ae household.real_cons_ae%TYPE,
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
    l_real          NUMBER;
    l_fixed         BOOLEAN;
    l_existing      PLS_INTEGER;

   
    TYPE t_num_tab IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
    l_err_index t_num_tab;
    l_err_code  t_num_tab;
  BEGIN
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
    SELECT COUNT(*) INTO l_existing FROM household;
    IF l_existing > 0 THEN
      pkg_errors.raise_error(pkg_errors.c_already_loaded, 'HOUSEHOLD: ' || l_existing || ' rows');
    END IF;

    p_run_id := start_run(c_file || ' + ' || file_of('STG_HOUSEHOLD'));

 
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
          l_fixed   := FALSE;
          l_minutes := to_num(l_src(i).s5cq2b);
          IF l_minutes NOT BETWEEN 0 AND 600 THEN
            log_issue(p_run_id, file_of('STG_HOUSEHOLD'), l_src(i).source_row, l_src(i).hhid,
                      's5cq2b', l_src(i).s5cq2b, 'RANGE',
                      'Water trip above 10 hours or negative: set to NULL', 'CORRECTED');
            l_minutes := NULL;
            l_fixed   := TRUE;
          END IF;
          l_real := to_num(l_src(i).sol_jan);
          IF l_src(i).sol_jan IS NOT NULL AND NVL(l_real, 0) <= 0 THEN
            log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 'sol_jan', l_src(i).sol_jan,
                      'RANGE', 'Real consumption not a number above 0: set to NULL', 'CORRECTED');
            l_real  := NULL;
            l_fixed := TRUE;
          END IF;
          IF l_fixed THEN g_corrected := g_corrected + 1; END IF;   -- rows, not issues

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
          l_hh(l_n).real_cons_ae     := l_real;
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
                                   adult_equiv, consumption, consumption_ae, real_cons_ae, quintile,
                                   poverty_status, water_source, water_minutes,
                                   grid_electricity, has_internet, toilet_type, is_outlier)
            VALUES (l_hh(i).eicv_hhid, l_hh(i).location_id, l_hh(i).urban_rural,
                    l_hh(i).weight, l_hh(i).hh_size, l_hh(i).adult_equiv,
                    l_hh(i).consumption, l_hh(i).consumption_ae, l_hh(i).real_cons_ae, l_hh(i).quintile,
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
                        bulk_error_text(l_err_code(j)), 'REJECTED');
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
    c_file CONSTANT VARCHAR2(100) := file_of('STG_PERSON');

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
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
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
    c_file CONSTANT VARCHAR2(100) := file_of('STG_SERVICES');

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
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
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
        SELECT 'VUP_DS' program_code, (SELECT location FROM user_external_locations WHERE table_name = 'STG_VUP_DS') file_name, source_row, hhid,
               s9d1q4 amount_text
          FROM stg_vup_ds  WHERE s9d1q2 = '1'
        UNION ALL
        SELECT 'VUP_CPW', (SELECT location FROM user_external_locations WHERE table_name = 'STG_VUP_CPW'), source_row, hhid, s9d2q11
          FROM stg_vup_cpw WHERE s9d2q1 = '1'
        UNION ALL
        SELECT 'VUP_EPW', (SELECT location FROM user_external_locations WHERE table_name = 'STG_VUP_EPW'), source_row, hhid, s9d3q10
          FROM stg_vup_epw WHERE s9d3q1 = '1'
        UNION ALL
        -- NSDS is paid per quarter: the year's amount is the sum of the four quarters
        SELECT 'NSDS', (SELECT location FROM user_external_locations WHERE table_name = 'STG_NSDS'), source_row, hhid,
               CASE WHEN COALESCE(s9d4q8a, s9d4q8b, s9d4q8c, s9d4q8d) IS NOT NULL THEN
                 TO_CHAR(NVL(TO_NUMBER(s9d4q8a DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8b DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8c DEFAULT NULL ON CONVERSION ERROR), 0)
                       + NVL(TO_NUMBER(s9d4q8d DEFAULT NULL ON CONVERSION ERROR), 0))
               END
          FROM stg_nsds    WHERE s9d4q1 = '1'
        UNION ALL
        SELECT 'VUP_FS', (SELECT location FROM user_external_locations WHERE table_name = 'STG_VUP_FS'), source_row, hhid, s9d5q4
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
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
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

  ---------------------------------------------------------------- income (transfers received)
  -- One row per sender of a household that received money (s9bq0 = 1).
  PROCEDURE load_income (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(100) := file_of('STG_TRANSFERS_IN');

    CURSOR c_src IS
      SELECT t.source_row, t.hhid, h.household_id, t.s9bq8 amount_text
        FROM stg_transfers_in t
        LEFT JOIN household h ON h.eicv_hhid = t.hhid
       WHERE t.s9bq0 = '1'
       ORDER BY t.source_row;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_inc IS RECORD (
      household_id household_income.household_id%TYPE,
      amount       household_income.amount_rwf%TYPE);
    TYPE t_inc_tab IS TABLE OF t_inc INDEX BY PLS_INTEGER;
    l_inc  t_inc_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;
    l_amount NUMBER;
    l_n      PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
    check_ready('HOUSEHOLD_INCOME');
    p_run_id := start_run(c_file);

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_inc.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        l_amount := to_num(l_src(i).amount_text);
        IF l_src(i).household_id IS NULL THEN
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 'hhid', l_src(i).hhid,
                    'NO_HH', 'Household not loaded (unknown or rejected)', 'REJECTED');
        ELSIF NVL(l_amount, -1) < 0 THEN
          -- amount_rwf is NOT NULL: a missing or bad amount cannot be corrected to NULL
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 's9bq8',
                    l_src(i).amount_text, 'BAD_VALUE', 'Amount received missing or not a positive number', 'REJECTED');
        ELSE
          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid;
          l_inc(l_n).household_id := l_src(i).household_id;
          l_inc(l_n).amount       := l_amount;
        END IF;
      END LOOP;

      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO household_income (household_id, source_type, amount_rwf, reference_months)
            VALUES (l_inc(i).household_id, 'TRANSFER_IN', l_inc(i).amount, 12);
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
  END load_income;

  ---------------------------------------------------------------- expenditure
  -- Four sources become one table (decisions D5, D6, D7):
  --   S9C  other spending, amount > 0        -> SOCIAL (ceremonies, gifts) or OTHER (taxes, other)
  --   S8A1 health items 66-76, 12 months     -> HEALTH
  --   S8A2 health items 55-65, 4 weeks x 13  -> HEALTH (annualised: 52 weeks / 4)
  --   poverty file exp1 / exp4 / exp5        -> EDUCATION 9001 / HOUSING 9004 water / 9005 electricity
  -- A row with no amount or amount 0 means "nothing spent" and is not read.
  -- A text amount becomes 1 here (DEFAULT must be a literal, -1 is not), so it IS read
  -- and the rules below reject it. A negative amount is read too.
  PROCEDURE load_expenditure (p_run_id OUT NUMBER) IS
    CURSOR c_src IS
      WITH src AS (
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_OTHER_EXP') file_name, source_row, hhid, s9cq1 item_text,
               CASE WHEN s9cq1 IN ('1', '2', '13') THEN 'OTHER' ELSE 'SOCIAL' END category,
               s9cq2 amount_text, 1 factor
          FROM stg_other_exp
         WHERE NVL(TO_NUMBER(s9cq2 DEFAULT 1 ON CONVERSION ERROR), 0) <> 0
        UNION ALL
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_EXP_12M'), source_row, hhid, s8a1q0, 'HEALTH', s8a1q3, 1
          FROM stg_exp_12m
         WHERE s8a1q2 = '1'
           AND TO_NUMBER(s8a1q0 DEFAULT NULL ON CONVERSION ERROR) BETWEEN 66 AND 76
        UNION ALL
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_EXP_4W'), source_row, hhid, s8a2q0, 'HEALTH', s8a2q3, 13
          FROM stg_exp_4w
         WHERE s8a2q2 = '1'
           AND TO_NUMBER(s8a2q0 DEFAULT NULL ON CONVERSION ERROR) BETWEEN 55 AND 65
        UNION ALL
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_POVERTY'), source_row, hhid, '9001', 'EDUCATION', exp1, 1
          FROM stg_poverty WHERE NVL(TO_NUMBER(exp1 DEFAULT 1 ON CONVERSION ERROR), 0) <> 0
        UNION ALL
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_POVERTY'), source_row, hhid, '9004', 'HOUSING', exp4, 1
          FROM stg_poverty WHERE NVL(TO_NUMBER(exp4 DEFAULT 1 ON CONVERSION ERROR), 0) <> 0
        UNION ALL
        SELECT (SELECT location FROM user_external_locations WHERE table_name = 'STG_POVERTY'), source_row, hhid, '9005', 'HOUSING', exp5, 1
          FROM stg_poverty WHERE NVL(TO_NUMBER(exp5 DEFAULT 1 ON CONVERSION ERROR), 0) <> 0
      )
      SELECT s.file_name, s.source_row, s.hhid, s.item_text, s.category, s.amount_text,
             s.factor, h.household_id
        FROM src s
        LEFT JOIN household h ON h.eicv_hhid = s.hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_exp IS RECORD (
      household_id household_expenditure.household_id%TYPE,
      item_code    household_expenditure.item_code%TYPE,
      category     household_expenditure.category%TYPE,
      amount       household_expenditure.amount_rwf%TYPE);
    TYPE t_exp_tab IS TABLE OF t_exp INDEX BY PLS_INTEGER;
    l_exp  t_exp_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;
    l_amount NUMBER;
    l_n      PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
    check_ready('HOUSEHOLD_EXPENDITURE');
    p_run_id := start_run('eicv7_other_exp/exp_12m/exp_4w/poverty.csv');

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_exp.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        l_amount := to_num(l_src(i).amount_text);
        IF l_src(i).household_id IS NULL THEN
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'hhid',
                    l_src(i).hhid, 'NO_HH', 'Household not loaded (unknown or rejected)', 'REJECTED');
        ELSIF to_num(l_src(i).item_text) IS NULL THEN
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'item',
                    l_src(i).item_text, 'BAD_CODE', 'Item code is not a number', 'REJECTED');
        ELSIF NVL(l_amount, -1) < 0 THEN
          log_issue(p_run_id, l_src(i).file_name, l_src(i).source_row, l_src(i).hhid, 'amount',
                    l_src(i).amount_text, 'BAD_VALUE', 'Amount spent is not a positive number', 'REJECTED');
        ELSE
          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid || '/' || l_src(i).item_text;
          l_exp(l_n).household_id := l_src(i).household_id;
          l_exp(l_n).item_code    := to_num(l_src(i).item_text);
          l_exp(l_n).category     := l_src(i).category;
          l_exp(l_n).amount       := ROUND(l_amount * l_src(i).factor, 2);   -- D6: x13 for 4-week items
        END IF;
      END LOOP;

      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO household_expenditure (household_id, item_code, category, amount_rwf, reference_months)
            VALUES (l_exp(i).household_id, l_exp(i).item_code, l_exp(i).category, l_exp(i).amount, 12);
          g_loaded := g_loaded + SQL%ROWCOUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            g_loaded := g_loaded + SQL%ROWCOUNT;
            l_err_index.DELETE; l_err_code.DELETE;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_index(j) := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_err_code(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            log_bulk_errors(p_run_id, 'expenditure', l_err_index, l_err_code, l_rows, l_keys);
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
  END load_expenditure;

  ---------------------------------------------------------------- assets (accounts, tontines)
  -- A person row can give two assets: an account (s10cq4 = 1, type from the institution
  -- s10cq5) and a tontine membership (s10cq8 = 1).
  PROCEDURE load_assets (p_run_id OUT NUMBER) IS
    c_file CONSTANT VARCHAR2(100) := file_of('STG_SAVINGS');

    CURSOR c_src IS
      WITH src AS (
        SELECT source_row, hhid, pid,
               CASE WHEN s10cq5 IN ('1', '2', '3') THEN 'BANK_ACCOUNT'   -- commercial, microfinance, cooperative bank
                    WHEN s10cq5 = '4'              THEN 'SACCO'
                    WHEN s10cq5 IN ('5', '6')      THEN 'MOBILE_MONEY'   -- MoMo, MoKash
                    ELSE 'OTHER' END asset_type,
               s10cq7 interest_code
          FROM stg_savings WHERE s10cq4 = '1'
        UNION ALL
        SELECT source_row, hhid, pid, 'TONTINE', NULL
          FROM stg_savings WHERE s10cq8 = '1'
      )
      SELECT s.source_row, s.hhid, s.pid, s.asset_type, s.interest_code, h.household_id
        FROM src s
        LEFT JOIN household h ON h.eicv_hhid = s.hhid;
    TYPE t_src_tab IS TABLE OF c_src%ROWTYPE;
    l_src t_src_tab;

    TYPE t_ast IS RECORD (
      household_id household_asset.household_id%TYPE,
      eicv_pid     household_asset.eicv_pid%TYPE,
      asset_type   household_asset.asset_type%TYPE,
      interest     household_asset.earns_interest%TYPE);
    TYPE t_ast_tab IS TABLE OF t_ast INDEX BY PLS_INTEGER;
    l_ast  t_ast_tab;
    l_rows t_int_tab;
    l_keys t_key_tab;
    l_err_index t_int_tab;
    l_err_code  t_int_tab;
    l_pid    NUMBER;
    l_n      PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ADMIN');          -- R5: only an administrator imports data
    check_ready('HOUSEHOLD_ASSET');
    p_run_id := start_run(c_file);

    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_src LIMIT c_batch_size;
      EXIT WHEN l_src.COUNT = 0;
      g_read := g_read + l_src.COUNT;
      l_ast.DELETE; l_rows.DELETE; l_keys.DELETE;
      l_n := 0;

      FOR i IN 1 .. l_src.COUNT LOOP
        IF l_src(i).household_id IS NULL THEN
          log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 'hhid', l_src(i).hhid,
                    'NO_HH', 'Household not loaded (unknown or rejected)', 'REJECTED');
        ELSE
          -- the person id is optional here: a bad one becomes NULL, the asset is kept
          l_pid := to_num(l_src(i).pid);
          IF l_src(i).pid IS NOT NULL AND NVL(l_pid, 0) NOT BETWEEN 1 AND 999 THEN
            log_issue(p_run_id, c_file, l_src(i).source_row, l_src(i).hhid, 'pid', l_src(i).pid,
                      'RANGE', 'Person id not 1-999: set to NULL', 'CORRECTED');
            l_pid := NULL;
            g_corrected := g_corrected + 1;
          END IF;

          l_n := l_n + 1;
          l_rows(l_n) := l_src(i).source_row;
          l_keys(l_n) := l_src(i).hhid || '/' || l_src(i).pid;
          l_ast(l_n).household_id := l_src(i).household_id;
          l_ast(l_n).eicv_pid     := l_pid;
          l_ast(l_n).asset_type   := l_src(i).asset_type;
          l_ast(l_n).interest     := CASE l_src(i).interest_code WHEN '1' THEN 'Y' WHEN '2' THEN 'N' END;
        END IF;
      END LOOP;

      IF l_n > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_n SAVE EXCEPTIONS
            INSERT INTO household_asset (household_id, eicv_pid, asset_type, earns_interest)
            VALUES (l_ast(i).household_id, l_ast(i).eicv_pid, l_ast(i).asset_type, l_ast(i).interest);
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
  END load_assets;

  ---------------------------------------------------------------- all
  PROCEDURE load_all IS
    l_run_id NUMBER;
  BEGIN
    pkg_security.require_role('ADMIN');
    load_households(l_run_id); DBMS_OUTPUT.PUT_LINE('households: run ' || l_run_id);
    load_members(l_run_id);    DBMS_OUTPUT.PUT_LINE('members:    run ' || l_run_id);
    load_services(l_run_id);   DBMS_OUTPUT.PUT_LINE('services:   run ' || l_run_id);
    load_support(l_run_id);    DBMS_OUTPUT.PUT_LINE('support:    run ' || l_run_id);
    load_income(l_run_id);     DBMS_OUTPUT.PUT_LINE('income:     run ' || l_run_id);
    load_expenditure(l_run_id);DBMS_OUTPUT.PUT_LINE('spending:   run ' || l_run_id);
    load_assets(l_run_id);     DBMS_OUTPUT.PUT_LINE('assets:     run ' || l_run_id);
  END load_all;

  
  PROCEDURE reset_loaded_data IS
    l_households PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ADMIN');
    SELECT COUNT(*) INTO l_households FROM household;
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
    pkg_audit.log_action('DATA_RESET', 'HOUSEHOLD', NULL, l_households || ' households', '0');
  END reset_loaded_data;

END pkg_import;
/
SHOW ERRORS PACKAGE BODY pkg_import
