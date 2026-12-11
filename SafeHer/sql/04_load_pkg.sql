-- =======================================================================================================================
-- SafeHer | 04_load_pkg.sql
-- PURPOSE:   The data-cleaning package. It moves the raw rows from the staging table (STG_WB_RAW) into the clean tables,
-- and it never loses a bad row: every bad row or bad value goes to REJECTED_ROWS with the reason.
-- TECHNIQUES: cursor, BULK COLLECT (read 1000 rows at a time),FORALL (write many rows at once), custom errors.
-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ========================================================================================================================
CREATE OR REPLACE PACKAGE safeher_load_pkg AS
  PROCEDURE run_load(p_user_id IN NUMBER);
  PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL);
END safeher_load_pkg;
/

CREATE OR REPLACE PACKAGE BODY safeher_load_pkg AS

  c_batch   CONSTANT PLS_INTEGER := 1000;
 
  c_regions CONSTANT VARCHAR2(1000) :=
    ',AFE,AFW,ARB,CEB,CSS,EAP,EAR,EAS,ECA,ECS,EMU,EUU,FCS,HIC,HPC,IBD,IBT,IDA,IDB,IDX,INX,LAC,LCN,LDC,LIC,LMC,LMY,LTE,MEA,MIC,MNA,NAC,OED,OSS,PRE,PSS,PST,SAS,SSA,SSF,SST,TEA,TEC,TLA,TMN,TSA,TSS,UMC,WLD,';

  
  CURSOR c_src IS
    SELECT ROWNUM AS src_row, s.* FROM stg_wb_raw s;

  TYPE t_src_tab  IS TABLE OF c_src%ROWTYPE;
  TYPE t_num_tab  IS TABLE OF NUMBER;
  TYPE t_code_tab IS TABLE OF VARCHAR2(100);
  TYPE t_txt_tab  IS TABLE OF VARCHAR2(1000);
  TYPE t_seen_tab IS TABLE OF BOOLEAN INDEX BY VARCHAR2(200);

 
  l_v_cc  t_code_tab := t_code_tab();
  l_v_sc  t_code_tab := t_code_tab();
  l_v_yr  t_num_tab  := t_num_tab();
  l_v_val t_num_tab  := t_num_tab();
  l_r_row t_num_tab  := t_num_tab();
  l_r_txt t_txt_tab  := t_txt_tab();
  l_r_why t_txt_tab  := t_txt_tab();

 
  v_load_id NUMBER;
  v_read    NUMBER := 0;
  v_loaded  NUMBER := 0;
  v_missing NUMBER := 0;

  PROCEDURE add_reject(p_row IN NUMBER, p_txt IN VARCHAR2, p_why IN VARCHAR2) IS
  BEGIN
    l_r_row.EXTEND; l_r_row(l_r_row.COUNT) := p_row;
    l_r_txt.EXTEND; l_r_txt(l_r_txt.COUNT) := SUBSTR(p_txt, 1, 1000);
    l_r_why.EXTEND; l_r_why(l_r_why.COUNT) := SUBSTR(p_why, 1, 200);
  END add_reject;

  
  PROCEDURE add_value(p_row IN NUMBER, p_cc IN VARCHAR2, p_sc IN VARCHAR2,
                      p_year IN NUMBER, p_text IN VARCHAR2) IS
    l_txt VARCHAR2(100) := TRIM(REPLACE(REPLACE(p_text, CHR(13)), CHR(10)));
    l_num NUMBER;
  BEGIN
    IF l_txt IS NULL OR l_txt = '..' THEN
      v_missing := v_missing + 1;        
      RETURN;
    END IF;

    BEGIN
      l_num := TO_NUMBER(l_txt, '999999999999.99999999999999',
                         'NLS_NUMERIC_CHARACTERS=''.,''');
    EXCEPTION
      WHEN OTHERS THEN
        add_reject(p_row, p_cc || ' | ' || p_sc || ' | ' || p_year || ' | ' || l_txt,
                   'Value is not a number');
        RETURN;
    END;

    IF p_sc LIKE '%.ZS' AND (l_num < 0 OR l_num > 100) THEN
      add_reject(p_row, p_cc || ' | ' || p_sc || ' | ' || p_year || ' | ' || l_txt,
                 'Percentage outside 0 to 100 (outlier)');
      RETURN;
    END IF;

    l_v_cc.EXTEND;  l_v_cc(l_v_cc.COUNT)   := p_cc;
    l_v_sc.EXTEND;  l_v_sc(l_v_sc.COUNT)   := p_sc;
    l_v_yr.EXTEND;  l_v_yr(l_v_yr.COUNT)   := p_year;
    l_v_val.EXTEND; l_v_val(l_v_val.COUNT) := l_num;
    v_loaded := v_loaded + 1;
  END add_value;


  PROCEDURE flush_batch IS
  BEGIN
    IF l_v_cc.COUNT > 0 THEN
      FORALL i IN 1 .. l_v_cc.COUNT
        INSERT INTO indicator_values (country_code, series_code, year_no, value_num)
        VALUES (l_v_cc(i), l_v_sc(i), l_v_yr(i), l_v_val(i));
    END IF;
    IF l_r_row.COUNT > 0 THEN
      FORALL i IN 1 .. l_r_row.COUNT
        INSERT INTO rejected_rows (load_id, source_name, source_row, raw_text, reason)
        VALUES (v_load_id, 'STG_WB_RAW', l_r_row(i), l_r_txt(i), l_r_why(i));
    END IF;
    l_v_cc.DELETE; l_v_sc.DELETE; l_v_yr.DELETE; l_v_val.DELETE;
    l_r_row.DELETE; l_r_txt.DELETE; l_r_why.DELETE;
  END flush_batch;

  PROCEDURE run_load(p_user_id IN NUMBER) IS
    l_rows t_src_tab;
    r      c_src%ROWTYPE;
    l_cc   VARCHAR2(20);
    l_sc   VARCHAR2(100);
    l_key  VARCHAR2(200);
    l_seen t_seen_tab;
  BEGIN
    v_load_id := NULL;
    
    safeher_security_pkg.require_action(p_user_id, 'RUN_LOAD');

    v_read := 0; v_loaded := 0; v_missing := 0;
    l_v_cc := t_code_tab(); l_v_sc := t_code_tab(); l_v_yr := t_num_tab(); l_v_val := t_num_tab();
    l_r_row := t_num_tab(); l_r_txt := t_txt_tab(); l_r_why := t_txt_tab();

    INSERT INTO load_log (status) VALUES ('RUNNING') RETURNING load_id INTO v_load_id;
    COMMIT;

    DELETE FROM indicator_values;  

   
    MERGE INTO countries c
    USING (SELECT TRIM(country_code) AS code,
                  MAX(TRIM(country_name)) AS nm
           FROM   stg_wb_raw
           WHERE  TRIM(country_code) IS NOT NULL
           AND    TRIM(series_code)  IS NOT NULL
           GROUP  BY TRIM(country_code)) s
    ON (c.country_code = s.code)
    WHEN NOT MATCHED THEN
      INSERT (country_code, country_name, is_region)
      VALUES (s.code, NVL(s.nm, s.code),
              CASE WHEN INSTR(c_regions, ',' || s.code || ',') > 0 THEN 'Y' ELSE 'N' END);

    
    MERGE INTO indicators i
    USING (SELECT TRIM(series_code) AS code,
                  MAX(TRIM(series_name)) AS nm
           FROM   stg_wb_raw
           WHERE  TRIM(country_code) IS NOT NULL
           AND    TRIM(series_code)  IS NOT NULL
           GROUP  BY TRIM(series_code)) s
    ON (i.series_code = s.code)
    WHEN NOT MATCHED THEN
      INSERT (series_code, series_name, topic)
      VALUES (s.code, NVL(s.nm, s.code),
              CASE WHEN s.code LIKE '%VAW%'  THEN 'VIOLENCE'
                   WHEN s.code LIKE 'SH.%'   THEN 'HEALTH'
                   WHEN s.code LIKE 'SE.%'   THEN 'EDUCATION'
                   WHEN s.code LIKE 'SL.%'   THEN 'WORK'
                   ELSE 'OTHER' END);

    
    OPEN c_src;
    LOOP
      FETCH c_src BULK COLLECT INTO l_rows LIMIT c_batch;
      EXIT WHEN l_rows.COUNT = 0;

      FOR i IN 1 .. l_rows.COUNT LOOP
        r := l_rows(i);
        v_read := v_read + 1;
        l_cc := TRIM(r.country_code);
        l_sc := TRIM(r.series_code);

        IF l_cc IS NULL AND l_sc IS NULL AND r.country_name IS NULL THEN
          add_reject(r.src_row, NULL, 'Blank line');
        ELSIF l_cc IS NULL OR l_sc IS NULL THEN
          add_reject(r.src_row, r.country_name || ' ' || r.series_name,
                     'Footer or note line, not data (no country code or series code)');
        ELSE
          l_key := l_cc || '|' || l_sc;
          IF l_seen.EXISTS(l_key) THEN
            add_reject(r.src_row, l_key, 'Duplicate country and series');
          ELSE
            l_seen(l_key) := TRUE;
        add_value(r.src_row, l_cc, l_sc, 2001, r.y2001);
        add_value(r.src_row, l_cc, l_sc, 2002, r.y2002);
        add_value(r.src_row, l_cc, l_sc, 2003, r.y2003);
        add_value(r.src_row, l_cc, l_sc, 2004, r.y2004);
        add_value(r.src_row, l_cc, l_sc, 2005, r.y2005);
        add_value(r.src_row, l_cc, l_sc, 2006, r.y2006);
        add_value(r.src_row, l_cc, l_sc, 2007, r.y2007);
        add_value(r.src_row, l_cc, l_sc, 2008, r.y2008);
        add_value(r.src_row, l_cc, l_sc, 2009, r.y2009);
        add_value(r.src_row, l_cc, l_sc, 2010, r.y2010);
        add_value(r.src_row, l_cc, l_sc, 2011, r.y2011);
        add_value(r.src_row, l_cc, l_sc, 2012, r.y2012);
        add_value(r.src_row, l_cc, l_sc, 2013, r.y2013);
        add_value(r.src_row, l_cc, l_sc, 2014, r.y2014);
        add_value(r.src_row, l_cc, l_sc, 2015, r.y2015);
        add_value(r.src_row, l_cc, l_sc, 2016, r.y2016);
        add_value(r.src_row, l_cc, l_sc, 2017, r.y2017);
        add_value(r.src_row, l_cc, l_sc, 2018, r.y2018);
        add_value(r.src_row, l_cc, l_sc, 2019, r.y2019);
        add_value(r.src_row, l_cc, l_sc, 2020, r.y2020);
        add_value(r.src_row, l_cc, l_sc, 2021, r.y2021);
        add_value(r.src_row, l_cc, l_sc, 2022, r.y2022);
        add_value(r.src_row, l_cc, l_sc, 2023, r.y2023);
        add_value(r.src_row, l_cc, l_sc, 2024, r.y2024);
        add_value(r.src_row, l_cc, l_sc, 2025, r.y2025);
          END IF;
        END IF;
      END LOOP;

      flush_batch;   
    END LOOP;
    CLOSE c_src;

    UPDATE load_log
    SET    finished_at    = SYSTIMESTAMP,
           rows_read      = v_read,
           rows_loaded    = v_loaded,
           rows_rejected  = (SELECT COUNT(*) FROM rejected_rows WHERE load_id = v_load_id),
           missing_values = v_missing,
           status         = 'DONE'
    WHERE  load_id = v_load_id;

    INSERT INTO audit_log (user_id, action, table_name, record_id, new_value)
    VALUES (p_user_id, 'LOAD', 'INDICATOR_VALUES', TO_CHAR(v_load_id),
            'Loaded ' || v_loaded || ' values, ' || v_missing || ' missing');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF c_src%ISOPEN THEN CLOSE c_src; END IF;
      IF v_load_id IS NOT NULL THEN
        UPDATE load_log SET status = 'FAILED', finished_at = SYSTIMESTAMP
        WHERE  load_id = v_load_id;
        COMMIT;
      END IF;
      RAISE;   
  END run_load;

  
  PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL) IS
    l_id NUMBER := p_load_id;
  BEGIN
    IF l_id IS NULL THEN
      SELECT MAX(load_id) INTO l_id FROM load_log;
    END IF;

    FOR r IN (SELECT * FROM load_log WHERE load_id = l_id) LOOP
      DBMS_OUTPUT.PUT_LINE('==============================================');
      DBMS_OUTPUT.PUT_LINE('  SAFEHER DATA LOAD REPORT  (load number ' || r.load_id || ')');
      DBMS_OUTPUT.PUT_LINE('==============================================');
      DBMS_OUTPUT.PUT_LINE(RPAD('Status',                         34) || r.status);
      DBMS_OUTPUT.PUT_LINE(RPAD('Lines read from the file',       34) || r.rows_read);
      DBMS_OUTPUT.PUT_LINE(RPAD('Values loaded (clean)',          34) || r.rows_loaded);
      DBMS_OUTPUT.PUT_LINE(RPAD('Values missing (..) not loaded', 34) || r.missing_values);
      DBMS_OUTPUT.PUT_LINE(RPAD('Rows or values rejected',        34) || r.rows_rejected);
      DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
      DBMS_OUTPUT.PUT_LINE('Why things were rejected:');
      FOR x IN (SELECT reason, COUNT(*) AS n
                FROM   rejected_rows
                WHERE  load_id = l_id
                GROUP  BY reason
                ORDER  BY n DESC) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(x.reason, 70) || x.n);
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('==============================================');
    END LOOP;
  END print_report;

END safeher_load_pkg;
/
SHOW ERRORS