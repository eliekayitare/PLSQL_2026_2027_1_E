-- Phase 2 checks (run as URUGO after run_import.sql). Every line must say PASS.
-- Expected values come from the profile and the load (docs/data_quality.md).
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
  n NUMBER;
  m NUMBER;
  l_last_run NUMBER;
  PROCEDURE check_it(p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6)
                         || RPAD(p_name, 46) || p_detail);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('--- staging zone');
  SELECT COUNT(*) INTO n FROM user_external_tables;
  check_it('External tables', n = 16, n || ' of 16');

  -- every external table must read as many rows as the converter wrote (manifest)
  SELECT COUNT(*) INTO n FROM stg_manifest m
   WHERE TO_NUMBER(m.row_count) <> CASE m.file_key
           WHEN 'poverty'      THEN (SELECT COUNT(*) FROM stg_poverty)
           WHEN 'household'    THEN (SELECT COUNT(*) FROM stg_household)
           WHEN 'person'       THEN (SELECT COUNT(*) FROM stg_person)
           WHEN 'services'     THEN (SELECT COUNT(*) FROM stg_services)
           WHEN 'vup_ds'       THEN (SELECT COUNT(*) FROM stg_vup_ds)
           WHEN 'vup_cpw'      THEN (SELECT COUNT(*) FROM stg_vup_cpw)
           WHEN 'vup_epw'      THEN (SELECT COUNT(*) FROM stg_vup_epw)
           WHEN 'nsds'         THEN (SELECT COUNT(*) FROM stg_nsds)
           WHEN 'vup_fs'       THEN (SELECT COUNT(*) FROM stg_vup_fs)
           WHEN 'transfers_in' THEN (SELECT COUNT(*) FROM stg_transfers_in)
           WHEN 'other_exp'    THEN (SELECT COUNT(*) FROM stg_other_exp)
           WHEN 'savings'      THEN (SELECT COUNT(*) FROM stg_savings)
           WHEN 'exp_12m'      THEN (SELECT COUNT(*) FROM stg_exp_12m)
           WHEN 'exp_4w'       THEN (SELECT COUNT(*) FROM stg_exp_4w)
         END;
  SELECT COUNT(*) INTO m FROM stg_manifest;
  check_it('Staged rows = manifest rows', n = 0 AND m = 14, (m - n) || ' of 14 files match');

  SELECT COUNT(*) INTO n FROM user_external_locations WHERE location LIKE 'test_%';
  check_it('No table left on a test file', n = 0, n || ' on test files');

  DBMS_OUTPUT.PUT_LINE('--- load runs');
  SELECT MAX(run_id) INTO l_last_run FROM import_run;
  SELECT COUNT(*) INTO n FROM import_run WHERE run_id > l_last_run - 7 AND status = 'DONE';
  check_it('Last 7 import runs DONE', n = 7, n || ' of 7');

  SELECT COUNT(*) INTO n FROM import_run
   WHERE run_id > l_last_run - 7 AND rows_read <> rows_loaded + rows_rejected;
  check_it('Read = loaded + rejected (every run)', n = 0, n || ' runs do not add up');

  SELECT COUNT(*) INTO n FROM rejected_record
   WHERE run_id > l_last_run - 7 AND action = 'REJECTED' AND reason_code = 'DUP_HH';
  check_it('D1: second beneficiary rows rejected', n = 6, n || ' DUP_HH');

  SELECT COUNT(*) INTO n FROM rejected_record
   WHERE run_id > l_last_run - 7 AND action = 'CORRECTED';
  check_it('D3: values corrected to NULL', n = 12, n || ' corrected values');

  DBMS_OUTPUT.PUT_LINE('--- curated tables');
  SELECT COUNT(*) INTO n FROM household;
  check_it('Households', n = 15054, n || ' of 15054');
  SELECT COUNT(*) INTO n FROM household_member;
  check_it('Household members', n = 62110, n || ' of 62110');
  SELECT COUNT(*) INTO n FROM service_access;
  check_it('Service access rows', n = 225810, n || ' of 225810');
  SELECT COUNT(*) INTO n FROM beneficiary_support;
  check_it('Programme support rows', n = 2043, n || ' of 2043');
  SELECT COUNT(*) INTO n FROM household_income;
  check_it('Income rows', n = 25039, n || ' of 25039');
  SELECT COUNT(*) INTO n FROM household_expenditure;
  check_it('Expenditure rows', n = 115848, n || ' of 115848');
  SELECT COUNT(*) INTO n FROM household_asset;
  check_it('Asset rows', n = 56218, n || ' of 56218');

  DBMS_OUTPUT.PUT_LINE('--- consistency');
  SELECT COUNT(*) INTO n FROM household h
   WHERE hh_size <> (SELECT COUNT(*) FROM household_member m WHERE m.household_id = h.household_id);
  check_it('Household size = members listed', n = 0, n || ' households differ');

  SELECT COUNT(*) INTO n FROM (
    SELECT h.household_id FROM household h
      LEFT JOIN service_access s ON s.household_id = h.household_id
     GROUP BY h.household_id HAVING COUNT(s.access_id) <> 15);
  check_it('Every household has 15 services', n = 0, n || ' households differ');

  SELECT COUNT(*) INTO n FROM (
    SELECT household_id, program_id, period_year FROM beneficiary_support
     GROUP BY household_id, program_id, period_year HAVING COUNT(*) > 1);
  check_it('R2: one support row per hh/programme/year', n = 0, n || ' repeated');

  SELECT COUNT(*) INTO n FROM service_access WHERE minutes_to_service > 600 OR distance_km > 50;
  check_it('D3: no travel > 10 h or > 50 km left', n = 0, n || ' rows');

  SELECT COUNT(*) INTO n FROM service_access WHERE minutes_to_service IS NULL;
  check_it('D2: no time stored as NULL, not 0', n = 67124, n || ' (67118 unused + 6 corrected)');

  SELECT COUNT(*) INTO n FROM household WHERE is_outlier = 'Y';
  check_it('D4: consumption outliers flagged, kept', n = 713, n || ' of 713');

  SELECT COUNT(*) INTO n FROM household_expenditure WHERE category = 'HEALTH';
  check_it('D5: health spending rows (S8A1 + S8A2)', n = 29931, n || ' of 29931 (20930 + 9001)');

  DBMS_OUTPUT.PUT_LINE('--- result against the published figure');
  SELECT ROUND(100 * SUM(CASE WHEN poverty_status <> 'NON_POOR' THEN weight * hh_size END)
                   / SUM(weight * hh_size), 2),
         ROUND(100 * SUM(CASE WHEN poverty_status = 'EXTREME_POOR' THEN weight * hh_size END)
                   / SUM(weight * hh_size), 2)
    INTO n, m FROM household;
  check_it('Poverty rate (population-weighted)', n = 27.37, n || ' %');
  check_it('Extreme poverty rate', m = 5.44, m || ' %');
END;
/
EXIT
