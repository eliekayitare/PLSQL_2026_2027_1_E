-- =====================================================================
-- 16_demo_tests.sql  (run as RSAMS in SQL Developer, F5 = Run Script)
-- Live demonstration of every business rule, role check, custom
-- exception and trigger. Each test prints PASS when the system behaves
-- as required (an expected error counts as PASS).
-- Uses its own collision 2025DEMO00001 and removes it at the end.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET DEFINE ON
-- password of the app users (the one chosen in build_database.bat)
DEFINE pw = "&&analyst_pw"

CREATE OR REPLACE PROCEDURE demo_expect (p_test VARCHAR2, p_block VARCHAR2, p_expected_code NUMBER) IS
BEGIN
  EXECUTE IMMEDIATE p_block;
  IF p_expected_code IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('PASS  ' || p_test);
  ELSE
    DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_test || '  (expected ORA' || p_expected_code || ', no error raised)');
  END IF;
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE = p_expected_code THEN
    DBMS_OUTPUT.PUT_LINE('PASS  ' || p_test);
    DBMS_OUTPUT.PUT_LINE('        -> ' || REGEXP_SUBSTR(SQLERRM, '^[^' || CHR(10) || ']+'));
  ELSE
    DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_test || '  -> ' || SQLERRM);
  END IF;
END demo_expect;
/

PROMPT ================= 1. ACCESS CONTROL (Rules 5, 6) =================
BEGIN
  pkg_security.logout;
  demo_expect('T01 direct INSERT without login is blocked by trigger',
    q'[INSERT INTO collisions (collision_index, collision_ref_no, collision_year, collision_date, police_force_code,
         latitude, longitude, severity_code) VALUES ('2025HACK00001','HACK00001',2025,DATE '2025-05-01',1,51.5,-0.1,3)]', -20005);
  demo_expect('T02 wrong password is refused',
    q'[BEGIN pkg_security.login('analyst1', 'wrong-password1'); END;]', -20004);
  demo_expect('T03 inactive account (analyst2) cannot log in',
    q'[BEGIN pkg_security.login('analyst2', '&pw'); END;]', -20002);
  demo_expect('T04 analyst logs in',
    q'[BEGIN pkg_security.login('analyst1', '&pw'); END;]', NULL);
  demo_expect('T05 analyst cannot add a collision (role check in PL/SQL)',
    q'[BEGIN pkg_data_ops.add_collision('2025DEMO00001', DATE '2025-06-01', '08:15', 1, 'E09000033', 51.5007, -0.1246, 3, 6, 30, 1, 1, 1); END;]', -20003);
  demo_expect('T06 analyst cannot create users',
    q'[BEGIN pkg_admin.create_user('hacker', 'Hacker', NULL, 'Passw0rd99', 'ADMIN'); END;]', -20003);
  demo_expect('T07 analyst cannot run the ETL',
    q'[BEGIN pkg_data_ops.run_etl; END;]', -20003);
END;
/

PROMPT ================= 2. DATA RULES (Rules 1-4) =================
BEGIN
  pkg_security.login('officer1', '&pw');
  demo_expect('T08 invalid speed limit is rejected',
    q'[BEGIN pkg_data_ops.add_collision('2025DEMO00001', DATE '2025-06-01', '08:15', 1, 'E09000033', 51.5007, -0.1246, 3, 6, 35, 1, 1, 1); END;]', -20012);
  demo_expect('T09 location outside Great Britain is rejected',
    q'[BEGIN pkg_data_ops.add_collision('2025DEMO00001', DATE '2025-06-01', '08:15', 1, 'E09000033', -1.95, 30.06, 3, 6, 30, 1, 1, 1); END;]', -20012);
  demo_expect('T10 future date is rejected',
    q'[BEGIN pkg_data_ops.add_collision('2027DEMO00001', DATE '2027-01-01', '08:15', 1, NULL, 51.5, -0.12, 3, 6, 30, 1, 1, 1); END;]', -20012);
  demo_expect('T11 officer adds a valid collision',
    q'[BEGIN pkg_data_ops.add_collision('2025DEMO00001', DATE '2025-06-01', '08:15', 1, 'E09000033', 51.5007, -0.1246, 3, 6, 30, 1, 1, 1); END;]', NULL);
  demo_expect('T12 Rule 1: duplicate collision ID is rejected',
    q'[BEGIN pkg_data_ops.add_collision('2025DEMO00001', DATE '2025-06-01', '08:15', 1, 'E09000033', 51.5007, -0.1246, 3, 6, 30, 1, 1, 1); END;]', -20011);
  demo_expect('T13 Rule 2: vehicle for a non-existent collision is rejected',
    q'[BEGIN pkg_data_ops.add_vehicle('2025NOPE00001', 1, 9); END;]', -20013);
  demo_expect('T14 add vehicle 1 (car)',
    q'[BEGIN pkg_data_ops.add_vehicle('2025DEMO00001', 1, 9, 1, 34, 1598); END;]', NULL);
  demo_expect('T15 Rule 4: vehicle reference 1 twice in the same collision is rejected',
    q'[BEGIN pkg_data_ops.add_vehicle('2025DEMO00001', 1, 1); END;]', -20011);
  demo_expect('T16 Rule 3: casualty for a missing vehicle is rejected',
    q'[BEGIN pkg_data_ops.add_casualty('2025DEMO00001', 1, 2, 3, 3); END;]', -20013);
  demo_expect('T17 add casualty 1 (pedestrian, slight)',
    q'[BEGIN pkg_data_ops.add_casualty('2025DEMO00001', 1, 1, 3, 3, 2, 41); END;]', NULL);
  demo_expect('T18 vehicle with casualties cannot be deleted',
    q'[BEGIN pkg_data_ops.delete_vehicle('2025DEMO00001', 1); END;]', -20014);
  demo_expect('T19 correction without a reason is rejected',
    q'[BEGIN pkg_data_ops.update_casualty_severity('2025DEMO00001', 1, 1, NULL); END;]', -20012);
END;
/

PROMPT ================= 3. TRIGGERS =================
DECLARE
  l_veh NUMBER; l_cas NUMBER; l_month NUMBER; l_hour NUMBER; l_wkend CHAR(1); l_alerts NUMBER; l_audit NUMBER; l_sev NUMBER;
BEGIN
  SELECT number_of_vehicles, number_of_casualties, collision_month, hour_of_day, is_weekend
    INTO l_veh, l_cas, l_month, l_hour, l_wkend FROM collisions WHERE collision_index = '2025DEMO00001';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_veh = 1 AND l_cas = 1 THEN 'PASS' ELSE 'FAIL' END ||
    '  T20 count triggers: vehicles=' || l_veh || ', casualties=' || l_cas);
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_month = 6 AND l_hour = 8 AND l_wkend = 'Y' THEN 'PASS' ELSE 'FAIL' END ||
    '  T21 calculated fields: month=' || l_month || ', hour=' || l_hour || ', weekend=' || l_wkend || ' (1 Jun 2025 was a Sunday)');

  SELECT COUNT(*) INTO l_alerts FROM risk_alerts WHERE alert_type = 'FATAL_CASUALTY' AND reference_key = '2025DEMO00001/C1';
  pkg_data_ops.update_casualty_severity('2025DEMO00001', 1, 1, 'Casualty died in hospital within 30 days');
  SELECT COUNT(*) - l_alerts INTO l_alerts FROM risk_alerts WHERE alert_type = 'FATAL_CASUALTY' AND reference_key = '2025DEMO00001/C1';
  SELECT severity_code INTO l_sev FROM collisions WHERE collision_index = '2025DEMO00001';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_alerts = 1 THEN 'PASS' ELSE 'FAIL' END || '  T22 fatal casualty raised ' || l_alerts || ' CRITICAL alert');
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_sev = 1 THEN 'PASS' ELSE 'FAIL' END || '  T23 collision severity follows the worst casualty: ' || l_sev);

  SELECT COUNT(*) INTO l_audit FROM audit_log WHERE object_key LIKE '2025DEMO00001%';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_audit >= 5 THEN 'PASS' ELSE 'FAIL' END || '  T24 audit trail rows for the demo collision: ' || l_audit);
END;
/
BEGIN
  demo_expect('T25 audit log cannot be updated',
    q'[UPDATE audit_log SET actor = 'nobody' WHERE ROWNUM = 1]', -20030);
  demo_expect('T26 audit log cannot be deleted',
    q'[DELETE FROM audit_log WHERE ROWNUM = 1]', -20030);
END;
/

PROMPT ================= 4. HOTSPOT FINDER (innovation) =================
DECLARE
  l_n     NUMBER;
  l_first t_hotspot;
BEGIN
  SELECT COUNT(*) INTO l_n FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10, NULL, 20));
  SELECT VALUE(h) INTO l_first FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10, NULL, 1)) h;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_n = 20 AND l_first.risk_score > 0 THEN 'PASS' ELSE 'FAIL' END ||
    '  T27 pipelined hotspot function returns 20 ranked squares; #1 = ' || l_first.local_authority ||
    ' (' || l_first.main_road || '), risk ' || l_first.risk_score);
END;
/
BEGIN
  demo_expect('T28 hotspot square size outside 0.25-10 km is rejected',
    q'[DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(pkg_hotspots.find_hotspots(50)); END;]', -20012);
END;
/

PROMPT ================= 5. CLEAN-UP (also audited) =================
BEGIN
  pkg_data_ops.delete_collision('2025DEMO00001', 'Demo record created by 16_demo_tests.sql');
  pkg_security.logout;
END;
/
DROP PROCEDURE demo_expect;

PROMPT ================= Audit trail of the demo =================
SET LINESIZE 220
SET PAGESIZE 100
COLUMN t FORMAT A8
COLUMN actor FORMAT A10
COLUMN action FORMAT A18
COLUMN object_name FORMAT A12
COLUMN object_key FORMAT A18
COLUMN what FORMAT A70
SELECT audit_id, TO_CHAR(event_time, 'HH24:MI:SS') t, actor, action, object_name, object_key,
       SUBSTR(NVL(new_values, details), 1, 70) what
  FROM audit_log
 WHERE object_key LIKE '2025DEMO00001%' OR (action IN ('ACCESS_DENIED','LOGIN_FAILED') AND event_time > SYSTIMESTAMP - INTERVAL '10' MINUTE)
 ORDER BY audit_id;
