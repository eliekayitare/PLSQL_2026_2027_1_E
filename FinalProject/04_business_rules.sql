-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 04_business_rules.sql
-- =====================================================================

-- Universal demo password for all staff accounts: 'pass123'

-- ----------------- SESSION PACKAGE -----------------------------------
CREATE OR REPLACE PACKAGE jetturn_session AS
  e_not_logged_in   EXCEPTION;
  e_bad_credentials EXCEPTION;
  e_inactive_user   EXCEPTION;
  e_unauthorized    EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_not_logged_in,   -20100);
  PRAGMA EXCEPTION_INIT(e_bad_credentials, -20111);
  PRAGMA EXCEPTION_INIT(e_inactive_user,   -20104);
  PRAGMA EXCEPTION_INIT(e_unauthorized,    -20110);

  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2);
  PROCEDURE logout;
  FUNCTION  current_staff_id RETURN NUMBER;
  FUNCTION  current_username RETURN VARCHAR2;
  FUNCTION  current_role     RETURN VARCHAR2;
  PROCEDURE require_login;
  PROCEDURE require_role(p_role IN VARCHAR2);
  PROCEDURE whoami;
END jetturn_session;
/

CREATE OR REPLACE PACKAGE BODY jetturn_session AS
  g_staff_id  NUMBER;
  g_username  VARCHAR2(30);
  g_role_name VARCHAR2(30);

  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2) AS
    v_staff staff%ROWTYPE;
    v_role  VARCHAR2(30);
  BEGIN
    IF p_password <> 'pass123' THEN
      RAISE_APPLICATION_ERROR(-20111,
        'Invalid username or password.');
    END IF;

    SELECT * INTO v_staff
    FROM   staff
    WHERE  LOWER(username) = LOWER(p_username);

    IF v_staff.status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20104,
        'Account '||p_username||' is '||v_staff.status||'. Operation blocked.');
    END IF;

    SELECT role_name INTO v_role FROM roles WHERE role_id = v_staff.role_id;

    g_staff_id  := v_staff.staff_id;
    g_username  := v_staff.username;
    g_role_name := v_role;

    DBMS_OUTPUT.PUT_LINE('Logged in as '||g_username||' ('||g_role_name||')');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20111,
        'Invalid username or password.');
  END login;

  PROCEDURE logout AS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Logged out: '||NVL(g_username, '(nobody)'));
    g_staff_id  := NULL;
    g_username  := NULL;
    g_role_name := NULL;
  END logout;

  FUNCTION current_staff_id RETURN NUMBER AS
  BEGIN RETURN g_staff_id; END;

  FUNCTION current_username RETURN VARCHAR2 AS
  BEGIN RETURN g_username; END;

  FUNCTION current_role RETURN VARCHAR2 AS
  BEGIN RETURN g_role_name; END;

  PROCEDURE require_login AS
    v_status VARCHAR2(10);
  BEGIN
    IF g_staff_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20100,
        'Not logged in. Call jetturn_session.login first.');
    END IF;

    SELECT status INTO v_status FROM staff WHERE staff_id = g_staff_id;
    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20104,
        'Account '||g_username||' is '||v_status||'. Operation blocked.');
    END IF;
  END require_login;

  PROCEDURE require_role(p_role IN VARCHAR2) AS
  BEGIN
    require_login;
    IF g_role_name NOT IN (p_role, 'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20110,
        'Access denied. This action requires role '||p_role||
        '. You are logged in as '||g_role_name||'.');
    END IF;
  END require_role;

  PROCEDURE whoami AS
  BEGIN
    IF g_staff_id IS NULL THEN
      DBMS_OUTPUT.PUT_LINE('Not logged in.');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Logged in as '||g_username||' ('||g_role_name||'), staff_id='||g_staff_id);
    END IF;
  END whoami;
END jetturn_session;
/

-- ----------------- CORE OPERATIONS PACKAGE ---------------------------
CREATE OR REPLACE PACKAGE jetturn_core AS
  e_boarding_lock     EXCEPTION;
  e_gate_conflict     EXCEPTION;
  e_flight_not_found  EXCEPTION;
  e_unknown_task_type EXCEPTION;
  e_task_not_started  EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_boarding_lock,     -20101);
  PRAGMA EXCEPTION_INIT(e_gate_conflict,     -20103);
  PRAGMA EXCEPTION_INIT(e_flight_not_found,  -20121);
  PRAGMA EXCEPTION_INIT(e_unknown_task_type, -20122);
  PRAGMA EXCEPTION_INIT(e_task_not_started,  -20123);

  PROCEDURE start_task(p_flight_id IN NUMBER, p_task_type IN VARCHAR2);
  PROCEDURE complete_task(p_flight_id IN NUMBER, p_task_type IN VARCHAR2);
  PROCEDURE assign_gate(p_flight_id IN NUMBER, p_gate_code IN VARCHAR2,
                        p_window_start IN NUMBER, p_window_end IN NUMBER);
  PROCEDURE open_boarding(p_flight_id IN NUMBER);
  PROCEDURE close_boarding(p_flight_id IN NUMBER);
  PROCEDURE log_delay(p_flight_id IN NUMBER, p_delay_code IN VARCHAR2,
                      p_minutes_over IN NUMBER);
  PROCEDURE show_flight_status(p_flight_id IN NUMBER);
END jetturn_core;
/

CREATE OR REPLACE PACKAGE BODY jetturn_core AS

  PROCEDURE start_task(p_flight_id IN NUMBER, p_task_type IN VARCHAR2) AS
    v_count  NUMBER;
    v_safety CHAR(1);
  BEGIN
    jetturn_session.require_role('GROUND_COORDINATOR');

    BEGIN
      SELECT safety_critical INTO v_safety
      FROM   ground_task_types WHERE task_type_code = p_task_type;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20122, 'Unknown task type: '||p_task_type);
    END;

    SELECT COUNT(*) INTO v_count FROM flights WHERE flight_id = p_flight_id;
    IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20121, 'Flight '||p_flight_id||' not found.');
    END IF;

    MERGE INTO flight_tasks ft
    USING (SELECT p_flight_id AS fid, p_task_type AS tt FROM dual) src
    ON (ft.flight_id = src.fid AND ft.task_type_code = src.tt)
    WHEN MATCHED THEN
      UPDATE SET started_at     = SYSDATE,
                 status         = 'IN_PROGRESS',
                 assigned_staff = jetturn_session.current_staff_id
    WHEN NOT MATCHED THEN
      INSERT (task_id, flight_id, task_type_code, assigned_staff, started_at, status)
      VALUES (seq_flight_tasks.NEXTVAL, p_flight_id, p_task_type,
              jetturn_session.current_staff_id, SYSDATE, 'IN_PROGRESS');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(p_task_type||' started for flight '||p_flight_id||
                         ' by '||jetturn_session.current_username);
  END start_task;

  PROCEDURE complete_task(p_flight_id IN NUMBER, p_task_type IN VARCHAR2) AS
  BEGIN
    jetturn_session.require_role('GROUND_COORDINATOR');

    UPDATE flight_tasks
    SET    completed_at = SYSDATE, status = 'COMPLETED'
    WHERE  flight_id = p_flight_id AND task_type_code = p_task_type;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20123,
        p_task_type||' not found for flight '||p_flight_id||'. Start the task first.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(p_task_type||' COMPLETED for flight '||p_flight_id);
  END complete_task;

  PROCEDURE assign_gate(p_flight_id IN NUMBER, p_gate_code IN VARCHAR2,
                        p_window_start IN NUMBER, p_window_end IN NUMBER) AS
    v_conflicts NUMBER;
    v_other     VARCHAR2(200);
  BEGIN
    jetturn_session.require_role('GATE_DISPATCHER');

    SELECT COUNT(*) INTO v_conflicts
    FROM   gate_assignments ga
    WHERE  ga.gate_code = p_gate_code
      AND  ga.flight_id <> p_flight_id
      AND  p_window_start - 30 < ga.window_end_min
      AND  p_window_end   + 30 > ga.window_start_min;

    IF v_conflicts > 0 THEN
      SELECT MIN('flight '||ga.flight_id||' ('||ga.window_start_min||'-'||ga.window_end_min||')')
      INTO   v_other
      FROM   gate_assignments ga
      WHERE  ga.gate_code = p_gate_code
        AND  ga.flight_id <> p_flight_id
        AND  p_window_start - 30 < ga.window_end_min
        AND  p_window_end   + 30 > ga.window_start_min;

      RAISE_APPLICATION_ERROR(-20103,
        'Gate '||p_gate_code||' conflict with '||v_other||
        ' (requires 30-min buffer).');
    END IF;

    INSERT INTO gate_assignments (
      assignment_id, flight_id, gate_code, window_start_min, window_end_min,
      assigned_by, assigned_at
    ) VALUES (
      seq_gate_assignments.NEXTVAL, p_flight_id, p_gate_code,
      p_window_start, p_window_end,
      jetturn_session.current_staff_id, SYSDATE
    );
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Gate '||p_gate_code||' assigned to flight '||p_flight_id||
                         ' ('||p_window_start||'-'||p_window_end||')');
  END assign_gate;

  PROCEDURE open_boarding(p_flight_id IN NUMBER) AS
    v_refuel VARCHAR2(15) := 'NOT_LOGGED';
    v_clean  VARCHAR2(15) := 'NOT_LOGGED';
  BEGIN
    jetturn_session.require_role('GATE_DISPATCHER');

    BEGIN
      SELECT status INTO v_refuel FROM flight_tasks
      WHERE flight_id = p_flight_id AND task_type_code = 'REFUEL';
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    BEGIN
      SELECT status INTO v_clean FROM flight_tasks
      WHERE flight_id = p_flight_id AND task_type_code = 'CLEAN';
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    IF v_refuel <> 'COMPLETED' OR v_clean <> 'COMPLETED' THEN
      RAISE_APPLICATION_ERROR(-20101,
        'Cannot open boarding for flight '||p_flight_id||
        '. REFUEL='||v_refuel||', CLEAN='||v_clean||
        ' (both must be COMPLETED).');
    END IF;

    MERGE INTO boarding_status bs
    USING (SELECT p_flight_id AS fid FROM dual) src
    ON (bs.flight_id = src.fid)
    WHEN MATCHED THEN
      UPDATE SET status = 'OPEN', opened_at = SYSDATE,
                 opened_by = jetturn_session.current_staff_id
    WHEN NOT MATCHED THEN
      INSERT (flight_id, status, opened_at, opened_by)
      VALUES (p_flight_id, 'OPEN', SYSDATE, jetturn_session.current_staff_id);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Boarding OPEN for flight '||p_flight_id);
  END open_boarding;

  PROCEDURE close_boarding(p_flight_id IN NUMBER) AS
  BEGIN
    jetturn_session.require_role('GATE_DISPATCHER');

    UPDATE boarding_status
    SET    status = 'CLOSED', closed_at = SYSDATE
    WHERE  flight_id = p_flight_id;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20121,
        'No boarding record for flight '||p_flight_id);
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Boarding CLOSED for flight '||p_flight_id);
  END close_boarding;

  PROCEDURE log_delay(p_flight_id IN NUMBER, p_delay_code IN VARCHAR2,
                      p_minutes_over IN NUMBER) AS
  BEGIN
    jetturn_session.require_login;

    INSERT INTO flight_delays (
      delay_id, flight_id, delay_code, minutes_over, logged_at, logged_by
    ) VALUES (
      seq_flight_delays.NEXTVAL, p_flight_id, p_delay_code, p_minutes_over,
      SYSDATE, jetturn_session.current_username
    );

    UPDATE flights SET delay_flag = 1
    WHERE flight_id = p_flight_id AND delay_flag = 0;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Delay '||p_delay_code||' logged for flight '||p_flight_id||
                         ' ('||p_minutes_over||' min over).');
  END log_delay;

  PROCEDURE show_flight_status(p_flight_id IN NUMBER) AS
    CURSOR c_tasks IS
      SELECT task_type_code, status, started_at, completed_at
      FROM   flight_tasks WHERE flight_id = p_flight_id
      ORDER  BY task_type_code;
    v_flight_num VARCHAR2(10);
    v_tail       VARCHAR2(10);
    v_board      VARCHAR2(10);
    v_gate       VARCHAR2(5);
  BEGIN
    jetturn_session.require_login;

    BEGIN
      SELECT flight_number, tail_number INTO v_flight_num, v_tail
      FROM flights WHERE flight_id = p_flight_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20121, 'Flight '||p_flight_id||' not found.');
    END;

    BEGIN
      SELECT status INTO v_board FROM boarding_status WHERE flight_id = p_flight_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN v_board := 'NONE'; END;

    BEGIN
      SELECT gate_code INTO v_gate FROM gate_assignments
      WHERE flight_id = p_flight_id AND ROWNUM = 1;
    EXCEPTION WHEN NO_DATA_FOUND THEN v_gate := 'NONE'; END;

    DBMS_OUTPUT.PUT_LINE('-------- Flight '||p_flight_id||' ('||v_flight_num||') --------');
    DBMS_OUTPUT.PUT_LINE('Tail      : '||v_tail);
    DBMS_OUTPUT.PUT_LINE('Gate      : '||v_gate);
    DBMS_OUTPUT.PUT_LINE('Boarding  : '||v_board);
    DBMS_OUTPUT.PUT_LINE('-- Ground tasks --');

    FOR r IN c_tasks LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.task_type_code,7)||' | '||RPAD(r.status,12)||
                           ' | start='||TO_CHAR(r.started_at,'HH24:MI:SS')||
                           ' | end='||TO_CHAR(r.completed_at,'HH24:MI:SS'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--------------------------------------');
  END show_flight_status;

END jetturn_core;
/

-- Verify both packages compiled with no errors.
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('JETTURN_SESSION', 'JETTURN_CORE')
ORDER  BY object_name, object_type;
