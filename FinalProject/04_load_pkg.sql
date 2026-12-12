-- =====================================================================
-- 04_load_pkg.sql : clean + load package
--   staging (ext_tsa_claims) --> reference tables + claims
--   bad rows --> rejected_claims (with the reason), nothing is lost
--   report   --> load_log + PKG_LOAD.PRINT_REPORT
-- Uses: custom exceptions, cursor, BULK COLLECT ... LIMIT, FORALL, packages
-- Run:  EXEC pkg_load.run_load(p_user_id => 1);     -- user 1 = admin
-- AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_load AS
  e_no_staging_data EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_staging_data, -20101);
  e_already_loaded  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_already_loaded,  -20102);

  FUNCTION parse_date  (p_txt IN VARCHAR2) RETURN DATE;
  FUNCTION parse_money (p_txt IN VARCHAR2) RETURN NUMBER;
  FUNCTION clean_text  (p_txt IN VARCHAR2, p_len IN NUMBER DEFAULT 100) RETURN VARCHAR2;

  PROCEDURE run_load (p_user_id IN NUMBER);                    -- does everything
  PROCEDURE print_report (p_load_id IN NUMBER DEFAULT NULL);   -- last load by default
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

  c_batch    CONSTANT PLS_INTEGER := 5000;   -- rows per BULK COLLECT / FORALL round
  c_min_year CONSTANT PLS_INTEGER := 2002;   -- the file covers 2002-2015 (TSA says 2002-2017)
  c_max_year CONSTANT PLS_INTEGER := 2017;

  ---------------------------------------------------------------
  -- Helpers
  ---------------------------------------------------------------
  FUNCTION parse_date (p_txt IN VARCHAR2) RETURN DATE IS
    -- The file mixes formats: '4-Jan-02' and '12/12/2002 0:00'
    TYPE t_fmt IS VARRAY(8) OF VARCHAR2(30);
    v_fmts t_fmt := t_fmt('DD-MON-RR','DD-MON-YYYY','MM/DD/YYYY HH24:MI',
                          'MM/DD/YYYY','YYYY-MM-DD HH24:MI:SS','YYYY-MM-DD',
                          'MM/DD/RR','DD-MON-RR HH24:MI');
    v_txt  VARCHAR2(40) := TRIM(p_txt);
    v_date DATE;
  BEGIN
    IF v_txt IS NULL OR v_txt IN ('-','N/A','NA','NULL') THEN RETURN NULL; END IF;
    FOR i IN 1 .. v_fmts.COUNT LOOP
      BEGIN
        v_date := TO_DATE(v_txt, v_fmts(i), 'NLS_DATE_LANGUAGE=ENGLISH');
        RETURN TRUNC(v_date);
      EXCEPTION WHEN OTHERS THEN NULL;   -- try the next format
      END;
    END LOOP;
    RETURN NULL;                          -- unreadable date
  END parse_date;

  FUNCTION parse_money (p_txt IN VARCHAR2) RETURN NUMBER IS
    -- the file also writes thousands with a semicolon, e.g. "$1;000.00"
    v_txt VARCHAR2(40) := REPLACE(REPLACE(REPLACE(REPLACE(TRIM(p_txt),'$',''),',',''),';',''),' ','');
  BEGIN
    IF v_txt IS NULL OR v_txt IN ('-','N/A','NA','NULL') THEN RETURN NULL; END IF;
    RETURN TO_NUMBER(v_txt);
  EXCEPTION WHEN OTHERS THEN RETURN NULL;
  END parse_money;

  FUNCTION clean_text (p_txt IN VARCHAR2, p_len IN NUMBER DEFAULT 100) RETURN VARCHAR2 IS
    v VARCHAR2(4000) := TRIM(REGEXP_REPLACE(p_txt, '\s+', ' '));
  BEGIN
    IF v IS NULL OR v IN ('-','N/A','NA','NULL') THEN RETURN NULL; END IF;
    RETURN SUBSTR(v, 1, p_len);
  END clean_text;

  -- The file has 16 spellings of status; map them to our 9 clean statuses.
  FUNCTION map_status (p_status IN VARCHAR2, p_disp IN VARCHAR2) RETURN NUMBER IS
    v VARCHAR2(600) := UPPER(NVL(p_status,'') || ' ' || NVL(p_disp,''));
  BEGIN
    IF    v LIKE '%CANCEL%'                              THEN RETURN 6;
    ELSIF v LIKE '%DENI%' OR v LIKE '%DENY%'             THEN RETURN 5;
    ELSIF v LIKE '%SETTLE%'                              THEN RETURN 4;
    ELSIF v LIKE '%APPROV%'                              THEN RETURN 3;
    ELSIF v LIKE '%INSUFFICIENT%'                        THEN RETURN 7;
    ELSIF v LIKE '%CONTRACT%'                            THEN RETURN 8;
    ELSIF v LIKE '%REVIEW%' OR v LIKE '%PENDING%'
       OR v LIKE '%LITIGATION%' OR v LIKE '%INVESTIGATION%' THEN RETURN 2;
    ELSIF TRIM(REPLACE(v,'-','')) IS NULL                THEN RETURN 9;   -- blank or '-' = unknown
    ELSE RETURN 1;
    END IF;
  END map_status;

  ---------------------------------------------------------------
  -- Reference tables: one row per distinct clean value
  ---------------------------------------------------------------
  PROCEDURE load_reference_data IS
  BEGIN
    MERGE INTO airports a
    USING (SELECT UPPER(TRIM(airport_code)) code,
                  MAX(clean_text(airport_name,150)) nm
             FROM ext_tsa_claims
            WHERE REGEXP_LIKE(UPPER(TRIM(airport_code)), '^[A-Z0-9]{3,4}$')
            GROUP BY UPPER(TRIM(airport_code))) s
       ON (a.airport_code = s.code)
     WHEN NOT MATCHED THEN INSERT (airport_code, airport_name)
          VALUES (s.code, NVL(s.nm, s.code));

    MERGE INTO airlines t
    USING (SELECT MIN(clean_text(airline_name,120)) nm FROM ext_tsa_claims
            WHERE clean_text(airline_name,120) IS NOT NULL
            GROUP BY UPPER(clean_text(airline_name,120))) s
       ON (UPPER(t.airline_name) = UPPER(s.nm))
     WHEN NOT MATCHED THEN INSERT (airline_name) VALUES (s.nm);

    MERGE INTO claim_types t
    USING (SELECT MIN(clean_text(claim_type,80)) nm FROM ext_tsa_claims
            WHERE clean_text(claim_type,80) IS NOT NULL
            GROUP BY UPPER(clean_text(claim_type,80))) s
       ON (UPPER(t.type_name) = UPPER(s.nm))
     WHEN NOT MATCHED THEN INSERT (type_name) VALUES (s.nm);

    MERGE INTO claim_sites t
    USING (SELECT MIN(clean_text(claim_site,80)) nm FROM ext_tsa_claims
            WHERE clean_text(claim_site,80) IS NOT NULL
            GROUP BY UPPER(clean_text(claim_site,80))) s
       ON (UPPER(t.site_name) = UPPER(s.nm))
     WHEN NOT MATCHED THEN INSERT (site_name) VALUES (s.nm);

    -- 'Item' can be several things separated by ';' (the file replaced commas with ';').
    -- We keep the FIRST part as the item category (about 160 distinct categories).
    MERGE INTO item_categories t
    USING (SELECT MIN(clean_text(REGEXP_SUBSTR(item,'[^;]+',1,1),120)) nm FROM ext_tsa_claims
            WHERE clean_text(REGEXP_SUBSTR(item,'[^;]+',1,1),120) IS NOT NULL
            GROUP BY UPPER(clean_text(REGEXP_SUBSTR(item,'[^;]+',1,1),120))) s
       ON (UPPER(t.item_name) = UPPER(s.nm))
     WHEN NOT MATCHED THEN INSERT (item_name) VALUES (s.nm);
    COMMIT;
  END load_reference_data;

  ---------------------------------------------------------------
  -- Main load
  ---------------------------------------------------------------
  PROCEDURE run_load (p_user_id IN NUMBER) IS
    -- ROWNUM follows the file order; the file's header is skipped, so file line = line_no + 1
    CURSOR c_stg IS
      SELECT ROWNUM line_no, e.* FROM ext_tsa_claims e;
    TYPE t_stg IS TABLE OF c_stg%ROWTYPE;
    v_stg t_stg;

    TYPE t_claim IS RECORD (
      claim_number VARCHAR2(30), received_date DATE, incident_date DATE,
      airport_code VARCHAR2(4), airline_id NUMBER, type_id NUMBER, site_id NUMBER,
      item_cat_id NUMBER, claim_amount NUMBER, close_amount NUMBER,
      status_id NUMBER, disposition VARCHAR2(40));
    TYPE t_claims IS TABLE OF t_claim INDEX BY PLS_INTEGER;
    v_good  t_claims;
    v_empty t_claim;     -- never assigned: used to reset v_rec for each row

    TYPE t_rej IS RECORD (line_no NUMBER, claim_number VARCHAR2(60),
                          raw_row VARCHAR2(2000), reason VARCHAR2(300));
    TYPE t_rejs IS TABLE OF t_rej INDEX BY PLS_INTEGER;
    v_bad t_rejs;

    TYPE t_idmap IS TABLE OF NUMBER INDEX BY VARCHAR2(200);
    m_airline t_idmap;  m_type t_idmap;  m_site t_idmap;  m_item t_idmap;
    TYPE t_seen IS TABLE OF BOOLEAN INDEX BY VARCHAR2(60);
    v_seen t_seen;
    TYPE t_known IS TABLE OF BOOLEAN INDEX BY VARCHAR2(4);
    v_airports t_known;

    v_load_id  NUMBER;
    v_staged   NUMBER := 0;
    v_loaded   NUMBER := 0;
    v_rejected NUMBER := 0;
    v_capped   NUMBER := 0;
    v_noamt    NUMBER := 0;
    v_exists   NUMBER;

    v_cn   VARCHAR2(60);
    v_rec  t_claim;
    v_ok   BOOLEAN;
    v_why  VARCHAR2(300);
    v_item VARCHAR2(120);
    v_ap   VARCHAR2(4);

    PROCEDURE reject (p_row IN c_stg%ROWTYPE, p_reason IN VARCHAR2) IS
      n PLS_INTEGER := v_bad.COUNT + 1;
    BEGIN
      v_bad(n).line_no      := p_row.line_no;
      v_bad(n).claim_number := SUBSTR(p_row.claim_number,1,60);
      v_bad(n).raw_row      := SUBSTR(p_row.claim_number||'|'||p_row.date_received||'|'||
                               p_row.incident_date||'|'||p_row.airport_code||'|'||
                               p_row.airline_name||'|'||p_row.claim_type||'|'||
                               p_row.claim_site||'|'||SUBSTR(p_row.item,1,200)||'|'||p_row.claim_amount||'|'||
                               SUBSTR(p_row.status,1,60)||'|'||p_row.close_amount||'|'||p_row.disposition,1,2000);
      v_bad(n).reason       := p_reason;
    END reject;

    PROCEDURE flush_batch IS
    BEGIN
      IF v_good.COUNT > 0 THEN
        FORALL i IN INDICES OF v_good
          INSERT INTO claims (claim_number, received_date, incident_date, airport_code,
                              airline_id, type_id, site_id, item_cat_id, claim_amount,
                              close_amount, status_id, disposition, source)
          VALUES (v_good(i).claim_number, v_good(i).received_date, v_good(i).incident_date,
                  v_good(i).airport_code, v_good(i).airline_id, v_good(i).type_id,
                  v_good(i).site_id, v_good(i).item_cat_id, v_good(i).claim_amount,
                  v_good(i).close_amount, v_good(i).status_id, v_good(i).disposition,
                  'TSA_FILE');
        v_loaded := v_loaded + v_good.COUNT;
        v_good.DELETE;
      END IF;
      IF v_bad.COUNT > 0 THEN
        FORALL i IN INDICES OF v_bad
          INSERT INTO rejected_claims (load_id, src_line_no, claim_number, raw_row, reject_reason)
          VALUES (v_load_id, v_bad(i).line_no, v_bad(i).claim_number, v_bad(i).raw_row, v_bad(i).reason);
        v_rejected := v_rejected + v_bad.COUNT;
        v_bad.DELETE;
      END IF;
      COMMIT;
    END flush_batch;

  BEGIN
    -- 1. WHO is allowed? (stops here for inactive users and wrong roles)
    pkg_security.check_access(p_user_id, 'LOAD_DATA');

    -- 2. Is there anything to load, and has it been loaded already?
    SELECT COUNT(*) INTO v_staged FROM ext_tsa_claims;
    IF v_staged = 0 THEN
      RAISE_APPLICATION_ERROR(-20101,
        'Staging table EXT_TSA_CLAIMS is empty. Check the CSV file and the directory object.');
    END IF;
    SELECT COUNT(*) INTO v_exists FROM claims WHERE source = 'TSA_FILE' AND ROWNUM = 1;
    IF v_exists > 0 THEN
      RAISE_APPLICATION_ERROR(-20102,
        'The TSA file was already loaded. To load again, run 00_reset.sql and rebuild first.');
    END IF;

    INSERT INTO load_log (rows_staged, loaded_by)
    VALUES (v_staged, pkg_security.current_username)
    RETURNING load_id INTO v_load_id;
    COMMIT;

    load_reference_data;

    FOR r IN (SELECT airline_id,  airline_name FROM airlines)         LOOP m_airline(UPPER(r.airline_name)) := r.airline_id;  END LOOP;
    FOR r IN (SELECT type_id,     type_name    FROM claim_types)      LOOP m_type(UPPER(r.type_name))       := r.type_id;     END LOOP;
    FOR r IN (SELECT site_id,     site_name    FROM claim_sites)      LOOP m_site(UPPER(r.site_name))       := r.site_id;     END LOOP;
    FOR r IN (SELECT item_cat_id, item_name    FROM item_categories)  LOOP m_item(UPPER(r.item_name))       := r.item_cat_id; END LOOP;
    FOR r IN (SELECT airport_code FROM airports)                      LOOP v_airports(r.airport_code)       := TRUE;          END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_stg LIMIT c_batch;
      EXIT WHEN v_stg.COUNT = 0;

      FOR i IN 1 .. v_stg.COUNT LOOP
        v_ok  := TRUE;
        v_why := NULL;
        v_rec := v_empty;

        -- 1. claim number: required and unique
        v_cn := clean_text(v_stg(i).claim_number, 30);
        IF v_cn IS NULL THEN
          v_ok := FALSE; v_why := 'Missing claim number';
        ELSIF v_seen.EXISTS(v_cn) THEN
          v_ok := FALSE; v_why := 'Duplicate claim number';
        END IF;

        -- 2. airport: required and valid code
        IF v_ok THEN
          v_ap := UPPER(TRIM(v_stg(i).airport_code));
          IF v_ap IS NULL OR NOT v_airports.EXISTS(v_ap) THEN
            v_ok := FALSE;
            v_why := 'Missing or invalid airport code: ' || NVL(v_stg(i).airport_code,'(blank)');
          END IF;
        END IF;

        -- 3. dates
        IF v_ok THEN
          v_rec.incident_date := parse_date(v_stg(i).incident_date);
          v_rec.received_date := parse_date(v_stg(i).date_received);
          IF v_rec.incident_date IS NULL THEN
            v_ok := FALSE; v_why := 'Missing or unreadable incident date';
          ELSIF v_rec.received_date IS NULL THEN
            v_ok := FALSE; v_why := 'Missing or unreadable received date';
          ELSIF EXTRACT(YEAR FROM v_rec.incident_date) NOT BETWEEN c_min_year - 1 AND c_max_year
             OR EXTRACT(YEAR FROM v_rec.received_date) NOT BETWEEN c_min_year AND c_max_year THEN
            v_ok := FALSE; v_why := 'Date outside the 2002-2017 range';
          ELSIF v_rec.incident_date > v_rec.received_date THEN
            v_ok := FALSE; v_why := 'Illogical dates: incident after received';
          END IF;
        END IF;

        -- 4. amounts
        IF v_ok THEN
          v_rec.claim_amount := parse_money(v_stg(i).claim_amount);
          v_rec.close_amount := parse_money(v_stg(i).close_amount);
          -- A blank or $0 amount is NOT rejected: the claim is real (the TSA stopped recording
          -- amounts in later years), so it is kept with an UNKNOWN amount (NULL).
          IF v_rec.claim_amount < 0 THEN
            v_ok := FALSE; v_why := 'Claim amount is negative';
          ELSIF v_rec.claim_amount > pkg_rules.c_max_claim_amount THEN
            v_ok := FALSE; v_why := 'Outlier: claim amount above ' || pkg_rules.c_max_claim_amount;
          ELSIF v_rec.close_amount < 0 THEN
            v_ok := FALSE; v_why := 'Negative close amount';
          END IF;
        END IF;

        IF v_ok THEN
          -- FIX 1 (not a reject): missing or zero claim amount -> store as unknown (NULL)
          IF v_rec.claim_amount IS NULL OR v_rec.claim_amount = 0 THEN
            v_rec.claim_amount := NULL;
            v_noamt := v_noamt + 1;
          END IF;

          -- FIX 2 (not a reject): paid amount higher than claimed amount -> cap it
          IF v_rec.close_amount > v_rec.claim_amount THEN
            v_rec.close_amount := v_rec.claim_amount;
            v_capped := v_capped + 1;
          END IF;

          v_rec.claim_number := v_cn;
          v_rec.airport_code := v_ap;

          -- lookups: a missing airline/type/site/item just stays NULL
          IF clean_text(v_stg(i).airline_name,120) IS NOT NULL THEN
            v_rec.airline_id := m_airline(UPPER(clean_text(v_stg(i).airline_name,120)));
          END IF;
          IF clean_text(v_stg(i).claim_type,80) IS NOT NULL THEN
            v_rec.type_id := m_type(UPPER(clean_text(v_stg(i).claim_type,80)));
          END IF;
          IF clean_text(v_stg(i).claim_site,80) IS NOT NULL THEN
            v_rec.site_id := m_site(UPPER(clean_text(v_stg(i).claim_site,80)));
          END IF;
          v_item := clean_text(REGEXP_SUBSTR(v_stg(i).item,'[^;]+',1,1),120);
          IF v_item IS NOT NULL THEN
            v_rec.item_cat_id := m_item(UPPER(v_item));
          END IF;

          v_rec.status_id   := map_status(v_stg(i).status, v_stg(i).disposition);
          v_rec.disposition := clean_text(v_stg(i).disposition, 40);

          v_seen(v_cn) := TRUE;
          v_good(v_good.COUNT + 1) := v_rec;
        ELSE
          reject(v_stg(i), v_why);
        END IF;
      END LOOP;

      flush_batch;
    END LOOP;
    CLOSE c_stg;

    UPDATE load_log
       SET finished_at = SYSTIMESTAMP, rows_loaded = v_loaded, rows_rejected = v_rejected,
           rows_fixed = v_capped, rows_no_amount = v_noamt, status = 'DONE'
     WHERE load_id = v_load_id;

    pkg_security.log_action('LOAD', 'LOAD_LOG', TO_CHAR(v_load_id), NULL, NULL,
                            'loaded=' || v_loaded || ' rejected=' || v_rejected,
                            'TSA claims file load');
    COMMIT;

    print_report(v_load_id);
  EXCEPTION
    WHEN OTHERS THEN
      DECLARE
        v_msg VARCHAR2(4000) := SQLERRM;
        v_code NUMBER := SQLCODE;
      BEGIN
        IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
        IF v_load_id IS NOT NULL THEN
          ROLLBACK;     -- only undo a load that actually started
          UPDATE load_log SET finished_at = SYSTIMESTAMP, status = 'FAILED' WHERE load_id = v_load_id;
          COMMIT;
        END IF;
        -- keep our own -20xxx messages exactly as written
        IF v_code BETWEEN -20999 AND -20000 THEN
          RAISE_APPLICATION_ERROR(v_code, REGEXP_REPLACE(v_msg, '^ORA-\d+:\s*', ''));
        ELSE
          RAISE;
        END IF;
      END;
  END run_load;

  ---------------------------------------------------------------
  -- Report: what was loaded and rejected
  ---------------------------------------------------------------
  PROCEDURE print_report (p_load_id IN NUMBER DEFAULT NULL) IS
    v_id NUMBER := p_load_id;
    l    load_log%ROWTYPE;
  BEGIN
    IF v_id IS NULL THEN SELECT MAX(load_id) INTO v_id FROM load_log; END IF;
    SELECT * INTO l FROM load_log WHERE load_id = v_id;

    DBMS_OUTPUT.PUT_LINE('Load run ' || v_id || ' started ' || TO_CHAR(l.started_at,'DD-MON-YYYY HH24:MI:SS')
                         || ' by ' || l.loaded_by);
    DBMS_OUTPUT.PUT_LINE('Status ........................ ' || l.status);
    DBMS_OUTPUT.PUT_LINE('Rows read from staging ........ ' || TO_CHAR(l.rows_staged,   'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows loaded into CLAIMS ....... ' || TO_CHAR(l.rows_loaded,   'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows rejected ................. ' || TO_CHAR(l.rows_rejected, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Close amounts capped (fixed) .. ' || TO_CHAR(l.rows_fixed,    'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Loaded with unknown amount .... ' || TO_CHAR(l.rows_no_amount,'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Check ......................... ' ||
        CASE WHEN l.rows_loaded + l.rows_rejected = l.rows_staged
             THEN 'OK - loaded + rejected = staged'
             ELSE 'MISMATCH - investigate' END);
    DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
    FOR r IN (SELECT reject_reason, COUNT(*) n FROM rejected_claims
               WHERE load_id = v_id GROUP BY reject_reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(SUBSTR(r.reject_reason,1,48),50,'.') || ' ' || TO_CHAR(r.n,'FM999,999,990'));
    END LOOP;
    IF l.finished_at IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('Load finished in ' ||
        ROUND(EXTRACT(SECOND FROM (l.finished_at - l.started_at)) +
              60 * EXTRACT(MINUTE FROM (l.finished_at - l.started_at))) ||
        ' s (BULK COLLECT LIMIT ' || c_batch || ', FORALL)');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('No load found. Run PKG_LOAD.RUN_LOAD first.');
  END print_report;

END pkg_load;
/
SHOW ERRORS

-- I runned this load package after the packages were created :
 SET SERVEROUTPUT ON SIZE UNLIMITED
-- EXEC pkg_load.run_load(p_user_id => 1);
