-- 1. Sequences for the two tables that have no identity column
CREATE SEQUENCE seq_fare_request START WITH 1 NOCACHE;
CREATE SEQUENCE seq_audit_log    START WITH 1 NOCACHE;

-- 3. Package pkg_rules: custom exceptions, role checks, audit helper
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_approval_pct CONSTANT NUMBER := 20;     -- rule 7 threshold
  g_bulk_load    BOOLEAN := FALSE;          -- TRUE only while loading the old GTFS feed

  e_bad_price       EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_price,       -20001);
  e_not_pending     EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_pending,     -20002);
  e_wrong_role      EXCEPTION; PRAGMA EXCEPTION_INIT(e_wrong_role,      -20003);
  e_time_order      EXCEPTION; PRAGMA EXCEPTION_INIT(e_time_order,      -20004);
  e_bad_frequency   EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_frequency,   -20005);
  e_other_agency    EXCEPTION; PRAGMA EXCEPTION_INIT(e_other_agency,    -20006);
  e_user_missing    EXCEPTION; PRAGMA EXCEPTION_INIT(e_user_missing,    -20007);
  e_inactive_user   EXCEPTION; PRAGMA EXCEPTION_INIT(e_inactive_user,   -20008);
  e_not_found       EXCEPTION; PRAGMA EXCEPTION_INIT(e_not_found,       -20009);
  e_expired_service EXCEPTION; PRAGMA EXCEPTION_INIT(e_expired_service, -20010);
  e_bad_decision    EXCEPTION; PRAGMA EXCEPTION_INIT(e_bad_decision,    -20011);
  e_stale_request   EXCEPTION; PRAGMA EXCEPTION_INIT(e_stale_request,   -20012);

  PROCEDURE set_bulk_load(p_on BOOLEAN);
  FUNCTION  get_role(p_user_id NUMBER) RETURN VARCHAR2;
  PROCEDURE require_role(p_user_id NUMBER, p_role VARCHAR2);
  FUNCTION  user_agency(p_user_id NUMBER) RETURN VARCHAR2;
  PROCEDURE require_own_agency(p_user_id NUMBER, p_agency_id VARCHAR2);
  PROCEDURE log_audit(p_table VARCHAR2, p_key VARCHAR2, p_action VARCHAR2,
                      p_old VARCHAR2, p_new VARCHAR2, p_user VARCHAR2);
  PROCEDURE flag_expired_services(p_user_id NUMBER);
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

  PROCEDURE set_bulk_load(p_on BOOLEAN) IS
  BEGIN
    g_bulk_load := p_on;
  END;

  -- Returns the role of an ACTIVE user; stops with a clear message otherwise (rule 6)
  FUNCTION get_role(p_user_id NUMBER) RETURN VARCHAR2 IS
    l_role   App_user.Role%TYPE;
    l_status App_user.Status%TYPE;
  BEGIN
    BEGIN
      SELECT Role, Status INTO l_role, l_status FROM App_user WHERE User_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20007, 'User ' || p_user_id || ' does not exist.');
    END;
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20008, 'Account of user ' || p_user_id || ' is inactive: no action is allowed.');
    END IF;
    RETURN l_role;
  END;

  PROCEDURE require_role(p_user_id NUMBER, p_role VARCHAR2) IS
    l_role App_user.Role%TYPE := get_role(p_user_id);
  BEGIN
    IF l_role <> p_role THEN
      RAISE_APPLICATION_ERROR(-20003, 'Access denied: role "' || l_role ||
        '" cannot do this action. Required role: "' || p_role || '".');
    END IF;
  END;

  FUNCTION user_agency(p_user_id NUMBER) RETURN VARCHAR2 IS
    l_agency App_user.Agency_id%TYPE;
  BEGIN
    SELECT Agency_id INTO l_agency FROM App_user WHERE User_id = p_user_id;
    RETURN l_agency;
  END;

  -- Rule 6: an agency planner may change only their own agency's data
  PROCEDURE require_own_agency(p_user_id NUMBER, p_agency_id VARCHAR2) IS
  BEGIN
    IF user_agency(p_user_id) IS NULL OR user_agency(p_user_id) <> p_agency_id THEN
      RAISE_APPLICATION_ERROR(-20006, 'Access denied: an agency planner may change only data of their own agency (' ||
        NVL(user_agency(p_user_id), 'none') || '), not agency ' || p_agency_id || '.');
    END IF;
  END;

  -- Rule 7 / requirement 6: who, what, old value, new value, when
  PROCEDURE log_audit(p_table VARCHAR2, p_key VARCHAR2, p_action VARCHAR2,
                      p_old VARCHAR2, p_new VARCHAR2, p_user VARCHAR2) IS
  BEGIN
    INSERT INTO Audit_log (Log_id, Table_name, Record_key, Action, Old_value, New_value, Changed_by)
    VALUES (seq_audit_log.NEXTVAL, SUBSTR(p_table,1,30), SUBSTR(p_key,1,100), SUBSTR(p_action,1,10),
            SUBSTR(p_old,1,500), SUBSTR(p_new,1,500), SUBSTR(p_user,1,50));
  END;

  -- Rule 5: flag services whose end date has passed (BULK COLLECT + FORALL)
  PROCEDURE flag_expired_services(p_user_id NUMBER) IS
    TYPE t_ids IS TABLE OF Service_Calender.Service_id%TYPE;
    l_ids t_ids;
  BEGIN
    require_role(p_user_id, 'Administrator');
    SELECT Service_id BULK COLLECT INTO l_ids
    FROM Service_Calender
    WHERE End_date < TRUNC(SYSDATE) AND Service_flag <> 'EXPIRED';

    IF l_ids.COUNT > 0 THEN
      FORALL i IN 1 .. l_ids.COUNT
        UPDATE Service_Calender SET Service_flag = 'EXPIRED' WHERE Service_id = l_ids(i);
      FORALL i IN 1 .. l_ids.COUNT
        INSERT INTO Audit_log (Log_id, Table_name, Record_key, Action, Old_value, New_value, Changed_by)
        VALUES (seq_audit_log.NEXTVAL, 'SERVICE_CALENDER', l_ids(i), 'FLAG', 'CURRENT', 'EXPIRED', TO_CHAR(p_user_id));
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(l_ids.COUNT || ' service(s) flagged as EXPIRED.');
  END;

END pkg_rules;
/

-- 4. Package pkg_fares: rule 7 (fare change above 20% needs regulator approval)
CREATE OR REPLACE PACKAGE pkg_fares AS
  PROCEDURE request_fare_change(p_user_id NUMBER, p_fare_id VARCHAR2, p_new_price NUMBER);
  PROCEDURE decide_fare_request(p_user_id NUMBER, p_request_id NUMBER, p_decision VARCHAR2);
END pkg_fares;
/

CREATE OR REPLACE PACKAGE BODY pkg_fares AS

  PROCEDURE request_fare_change(p_user_id NUMBER, p_fare_id VARCHAR2, p_new_price NUMBER) IS
    l_old    Fare_Attribute.Price%TYPE;
    l_agency Fare_Attribute.Agency_id%TYPE;
    l_req    NUMBER;
  BEGIN
    pkg_rules.require_role(p_user_id, 'Agency Planner');
    BEGIN
      SELECT Price, Agency_id INTO l_old, l_agency FROM Fare_Attribute WHERE Fare_id = p_fare_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20009, 'Fare ' || p_fare_id || ' does not exist.');
    END;
    pkg_rules.require_own_agency(p_user_id, l_agency);

    IF p_new_price IS NULL OR p_new_price < 0 OR p_new_price = l_old THEN
      RAISE_APPLICATION_ERROR(-20001, 'Invalid fare: the new price must be 0 or more and different from the current price (' || l_old || ' RWF).');
    END IF;

    IF p_new_price > l_old
       AND (l_old = 0 OR (p_new_price - l_old) / l_old * 100 > pkg_rules.c_approval_pct) THEN
      l_req := seq_fare_request.NEXTVAL;
      INSERT INTO Fare_change_request (Request_id, Fare_id, Old_price, New_price, Agency_Planner_id)
      VALUES (l_req, p_fare_id, l_old, p_new_price, p_user_id);
      pkg_rules.log_audit('FARE_CHANGE_REQUEST', TO_CHAR(l_req), 'REQUEST',
                          TO_CHAR(l_old), TO_CHAR(p_new_price), TO_CHAR(p_user_id));
      DBMS_OUTPUT.PUT_LINE('Increase above ' || pkg_rules.c_approval_pct ||
                           '%: request ' || l_req || ' sent to a regulator for approval.');
    ELSE
      UPDATE Fare_Attribute SET Price = p_new_price WHERE Fare_id = p_fare_id;
      pkg_rules.log_audit('FARE_ATTRIBUTE', p_fare_id, 'UPDATE',
                          TO_CHAR(l_old), TO_CHAR(p_new_price), TO_CHAR(p_user_id));
      DBMS_OUTPUT.PUT_LINE('Fare ' || p_fare_id || ' changed from ' || l_old || ' to ' || p_new_price || ' RWF.');
    END IF;
    COMMIT;
  END request_fare_change;

  PROCEDURE decide_fare_request(p_user_id NUMBER, p_request_id NUMBER, p_decision VARCHAR2) IS
    l_dec    VARCHAR2(10) := UPPER(TRIM(p_decision));
    l_fare   Fare_change_request.Fare_id%TYPE;
    l_old    Fare_change_request.Old_price%TYPE;
    l_new    Fare_change_request.New_price%TYPE;
    l_status Fare_change_request.Status%TYPE;
    l_now    Fare_Attribute.Price%TYPE;
  BEGIN
    pkg_rules.require_role(p_user_id, 'Regulator Officer');
    BEGIN
      SELECT Fare_id, Old_price, New_price, Status
      INTO l_fare, l_old, l_new, l_status
      FROM Fare_change_request WHERE Request_id = p_request_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20009, 'Fare change request ' || p_request_id || ' does not exist.');
    END;

    IF l_status <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Request ' || p_request_id || ' is already ' || l_status ||
                              '. Only PENDING requests can be decided.');
    END IF;
    IF l_dec NOT IN ('APPROVED', 'REJECTED') THEN
      RAISE_APPLICATION_ERROR(-20011, 'Decision must be APPROVED or REJECTED (got "' || p_decision || '").');
    END IF;

    IF l_dec = 'APPROVED' THEN
      SELECT Price INTO l_now FROM Fare_Attribute WHERE Fare_id = l_fare FOR UPDATE;
      IF l_now <> l_old THEN
        RAISE_APPLICATION_ERROR(-20012, 'Fare ' || l_fare || ' changed to ' || l_now ||
                                ' since the request was made. Reject it and ask for a new request.');
      END IF;
      UPDATE Fare_Attribute SET Price = l_new WHERE Fare_id = l_fare;
      pkg_rules.log_audit('FARE_ATTRIBUTE', l_fare, 'UPDATE', TO_CHAR(l_old), TO_CHAR(l_new), TO_CHAR(p_user_id));
    END IF;

    UPDATE Fare_change_request
    SET Status = l_dec, Regulator_Officer_id = p_user_id
    WHERE Request_id = p_request_id;
    pkg_rules.log_audit('FARE_CHANGE_REQUEST', TO_CHAR(p_request_id),
                        CASE l_dec WHEN 'APPROVED' THEN 'APPROVE' ELSE 'REJECT' END,
                        l_status, l_dec, TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' ' || l_dec || '.');
  END decide_fare_request;

END pkg_fares;
/

-- 5. Triggers

-- Rule 5: a trip can be scheduled only under a current service.
-- The real GTFS feed expired on 25 Feb 2021, so the loader must call
-- pkg_rules.set_bulk_load(TRUE) first and set it back to FALSE afterwards.
CREATE OR REPLACE TRIGGER trg_trip_service_current
BEFORE INSERT OR UPDATE OF Service_id ON Trip
FOR EACH ROW
DECLARE
  l_end DATE;
BEGIN
  IF pkg_rules.g_bulk_load THEN
    RETURN;
  END IF;
  BEGIN
    SELECT End_date INTO l_end FROM Service_Calender WHERE Service_id = :NEW.Service_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Service ' || :NEW.Service_id || ' does not exist.');
  END;
  IF l_end < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20010, 'Trip ' || :NEW.Trip_id || ' cannot be scheduled: service ' ||
      :NEW.Service_id || ' expired on ' || TO_CHAR(l_end, 'DD-MON-YYYY') || '.');
  END IF;
END;
/

-- Rule 3: window starts before it ends, headway 60 to 3600 s, windows of one trip do not overlap
CREATE OR REPLACE TRIGGER trg_frequency_rules
FOR INSERT OR UPDATE ON Frequency
COMPOUND TRIGGER
  TYPE t_set IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
  g_trips t_set;

  BEFORE EACH ROW IS
  BEGIN
    IF :NEW.Start_secs >= :NEW.End_secs THEN
      RAISE_APPLICATION_ERROR(-20005, 'Frequency window of trip ' || :NEW.Trip_id || ' must start before it ends.');
    END IF;
    IF :NEW.Headway_secs NOT BETWEEN 60 AND 3600 THEN
      RAISE_APPLICATION_ERROR(-20005, 'Headway of trip ' || :NEW.Trip_id ||
        ' must be between 60 and 3600 seconds (got ' || :NEW.Headway_secs || ').');
    END IF;
    g_trips(:NEW.Trip_id) := 1;
  END BEFORE EACH ROW;

  AFTER STATEMENT IS
    l_trip VARCHAR2(40);
    l_cnt  NUMBER;
  BEGIN
    l_trip := g_trips.FIRST;
    WHILE l_trip IS NOT NULL LOOP
      SELECT COUNT(*) INTO l_cnt
      FROM Frequency a JOIN Frequency b
        ON a.Trip_id = b.Trip_id AND a.Start_secs < b.Start_secs AND b.Start_secs < a.End_secs
      WHERE a.Trip_id = l_trip;
      IF l_cnt > 0 THEN
        g_trips.DELETE;
        RAISE_APPLICATION_ERROR(-20005, 'Frequency windows of trip ' || l_trip || ' overlap.');
      END IF;
      l_trip := g_trips.NEXT(l_trip);
    END LOOP;
    g_trips.DELETE;
  END AFTER STATEMENT;
END trg_frequency_rules;
/

-- Rule 4: arrival not after departure; times increase with stop sequence within a trip
CREATE OR REPLACE TRIGGER trg_stop_time_rules
FOR INSERT OR UPDATE ON Stop_Time
COMPOUND TRIGGER
  TYPE t_set IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
  g_trips t_set;

  BEFORE EACH ROW IS
  BEGIN
    IF :NEW.Arrival_secs > :NEW.Departure_secs THEN
      RAISE_APPLICATION_ERROR(-20004, 'Trip ' || :NEW.Trip_id || ', stop sequence ' ||
        :NEW.Stop_Sequence || ': arrival cannot be after departure.');
    END IF;
    g_trips(:NEW.Trip_id) := 1;
  END BEFORE EACH ROW;

  AFTER STATEMENT IS
    l_trip VARCHAR2(40);
    l_cnt  NUMBER;
  BEGIN
    l_trip := g_trips.FIRST;
    WHILE l_trip IS NOT NULL LOOP
      SELECT COUNT(*) INTO l_cnt
      FROM (SELECT Arrival_secs,
                   LAG(Departure_secs) OVER (ORDER BY Stop_Sequence) AS prev_dep
            FROM Stop_Time WHERE Trip_id = l_trip)
      WHERE prev_dep IS NOT NULL AND Arrival_secs < prev_dep;
      IF l_cnt > 0 THEN
        g_trips.DELETE;
        RAISE_APPLICATION_ERROR(-20004, 'Stop times of trip ' || l_trip || ' do not increase with stop sequence.');
      END IF;
      l_trip := g_trips.NEXT(l_trip);
    END LOOP;
    g_trips.DELETE;
  END AFTER STATEMENT;
END trg_stop_time_rules;
/

