-- =====================================================================
-- JetTurn tests for business rules and custom exceptions.
-- Run this after 04_business_rules.sql.
-- Enable DBMS Output (View -> DBMS Output -> + jetturn_conn) before F5.
-- =====================================================================

SET SERVEROUTPUT ON;

-- Pick two real flight IDs to test with.
VARIABLE v_flight_a NUMBER;
VARIABLE v_flight_b NUMBER;

BEGIN
  SELECT MIN(flight_id)     INTO :v_flight_a FROM flights;
  SELECT MIN(flight_id) + 1 INTO :v_flight_b FROM flights;
  DBMS_OUTPUT.PUT_LINE('Using flight A='||:v_flight_a||'  flight B='||:v_flight_b);
END;
/

PROMPT
PROMPT ================ TEST 1: Login as ADMIN ================
BEGIN jetturn_session.login('hornella_admin', 'pass123'); END;
/

PROMPT
PROMPT ================ TEST 2: Wrong password ================
BEGIN
  jetturn_session.login('hornella_admin', 'wrongpass');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 3: Inactive user cannot log in ================
BEGIN
  jetturn_session.login('coord_10', 'pass123');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 4: Login as ground coordinator ================
BEGIN jetturn_session.login('coord_01', 'pass123'); END;
/

PROMPT
PROMPT ================ TEST 5: Rule 1 (Boarding Lock) - try to open boarding without completing tasks ================
BEGIN
  jetturn_session.login('dispatch_01', 'pass123');
  jetturn_core.open_boarding(:v_flight_a);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 6: Dispatcher cannot start a ground task (wrong role) ================
BEGIN
  jetturn_core.start_task(:v_flight_a, 'REFUEL');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 7: Happy path - coordinator completes REFUEL and CLEAN ================
BEGIN
  jetturn_session.login('coord_01', 'pass123');
  jetturn_core.start_task(:v_flight_a, 'REFUEL');
  jetturn_core.complete_task(:v_flight_a, 'REFUEL');
  jetturn_core.start_task(:v_flight_a, 'CLEAN');
  jetturn_core.complete_task(:v_flight_a, 'CLEAN');
END;
/

PROMPT
PROMPT ================ TEST 8: Dispatcher now opens boarding (should succeed) ================
BEGIN
  jetturn_session.login('dispatch_01', 'pass123');
  jetturn_core.open_boarding(:v_flight_a);
END;
/

PROMPT
PROMPT ================ TEST 9: Dispatcher assigns a gate ================
BEGIN
  jetturn_core.assign_gate(:v_flight_a, 'A1', 500, 540);
END;
/

PROMPT
PROMPT ================ TEST 10: Rule 3 (Gate Conflict) - overlapping window in same gate ================
BEGIN
  jetturn_core.assign_gate(:v_flight_b, 'A1', 520, 560);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 11: Rule 4 (Inactive Staff) - suspend a coordinator, check their actions fail ================
BEGIN
  -- suspend coord_01 (as admin)
  jetturn_session.login('hornella_admin', 'pass123');
  UPDATE staff SET status='SUSPENDED' WHERE username='coord_01';
  COMMIT;

  -- now coord_01 tries to act
  jetturn_session.login('coord_01', 'pass123');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

-- Restore so later tests still work.
UPDATE staff SET status='ACTIVE' WHERE username='coord_01';
COMMIT;

PROMPT
PROMPT ================ TEST 12: Not logged in - any action blocked ================
BEGIN
  jetturn_session.logout;
  jetturn_core.start_task(:v_flight_a, 'REFUEL');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM); END;
/

PROMPT
PROMPT ================ TEST 13: Show the full status of flight A ================
BEGIN
  jetturn_session.login('hornella_admin', 'pass123');
  jetturn_core.show_flight_status(:v_flight_a);
END;
/

PROMPT
PROMPT ================ END OF TESTS ================
