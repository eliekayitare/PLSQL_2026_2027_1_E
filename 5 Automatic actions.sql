==============================================================================================
--1. NOTIFICATION   trg_fare_request_alert       a planner submits a fare increase above 20%
--2. BLOCKING       trg_fare_block_direct_incr   someone updates a fare price directly
--3. STATUS UPDATE  trg_service_auto_flag        a service is inserted or its end date changes
--4. CALCULATED     trg_frequency_calc           a headway is inserted or changed
--5. LIMIT ALERT    trg_long_headway_alert       a headway goes above 30 minutes
==============================================================================================

-- 1. New table and sequence for alerts, new calculated column
CREATE SEQUENCE seq_alert START WITH 1 NOCACHE;

CREATE TABLE Alert (
  Alert_id    NUMBER PRIMARY KEY,
  Alert_type  VARCHAR2(30)  NOT NULL,
  Target_role VARCHAR2(30),
  Message     VARCHAR2(400) NOT NULL,
  Related_key VARCHAR2(100),
  Status      VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  Created_at  TIMESTAMP DEFAULT SYSTIMESTAMP,
  CONSTRAINT chk_alert_status CHECK (Status IN ('OPEN', 'READ'))
);

ALTER TABLE Frequency ADD (Trips_per_hour NUMBER(8,2));

-- 2. pkg_fares body, replaced with one change: the decision is saved as APPROVED
--    BEFORE the price is updated, so the blocking trigger (action 2) can see the approval.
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
    END IF;

    -- decision first, price second
    UPDATE Fare_change_request
    SET Status = l_dec, Regulator_Officer_id = p_user_id
    WHERE Request_id = p_request_id;

    IF l_dec = 'APPROVED' THEN
      UPDATE Fare_Attribute SET Price = l_new WHERE Fare_id = l_fare;
      pkg_rules.log_audit('FARE_ATTRIBUTE', l_fare, 'UPDATE', TO_CHAR(l_old), TO_CHAR(l_new), TO_CHAR(p_user_id));
    END IF;

    pkg_rules.log_audit('FARE_CHANGE_REQUEST', TO_CHAR(p_request_id),
                        CASE l_dec WHEN 'APPROVED' THEN 'APPROVE' ELSE 'REJECT' END,
                        l_status, l_dec, TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Request ' || p_request_id || ' ' || l_dec || '.');
  END decide_fare_request;

END pkg_fares;
/

-- 3. The five triggers
-- Action 1 (notification): a fare increase above 20% creates an alert for the regulators
CREATE OR REPLACE TRIGGER trg_fare_request_alert
AFTER INSERT ON Fare_change_request
FOR EACH ROW
BEGIN
  INSERT INTO Alert (Alert_id, Alert_type, Target_role, Message, Related_key)
  VALUES (seq_alert.NEXTVAL, 'FARE_REQUEST', 'Regulator Officer',
          'Fare ' || :NEW.Fare_id || ': increase from ' || :NEW.Old_price || ' to ' || :NEW.New_price ||
          ' RWF (+' || ROUND((:NEW.New_price - :NEW.Old_price) / NULLIF(:NEW.Old_price, 0) * 100, 1) ||
          '%) waits for your approval.',
          TO_CHAR(:NEW.Request_id));
END;
/

-- Action 2 (blocking): a direct price increase above 20% is refused unless an APPROVED request matches it
CREATE OR REPLACE TRIGGER trg_fare_block_direct_incr
BEFORE UPDATE OF Price ON Fare_Attribute
FOR EACH ROW
DECLARE
  l_n NUMBER;
BEGIN
  IF :NEW.Price > :OLD.Price
     AND (:OLD.Price = 0 OR (:NEW.Price - :OLD.Price) / :OLD.Price * 100 > pkg_rules.c_approval_pct) THEN
    SELECT COUNT(*) INTO l_n
    FROM Fare_change_request
    WHERE Fare_id = :NEW.Fare_id AND Old_price = :OLD.Price
      AND New_price = :NEW.Price AND Status = 'APPROVED';
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20016, 'Fare ' || :NEW.Fare_id || ': an increase above ' || pkg_rules.c_approval_pct ||
        '% (' || :OLD.Price || ' to ' || :NEW.Price || ' RWF) needs an APPROVED regulator request.');
    END IF;
  END IF;
END;
/

-- Action 3 (status update): the service flag follows the end date automatically
CREATE OR REPLACE TRIGGER trg_service_auto_flag
BEFORE INSERT OR UPDATE OF End_date ON Service_Calender
FOR EACH ROW
BEGIN
  :NEW.Service_flag := CASE WHEN :NEW.End_date < TRUNC(SYSDATE) THEN 'EXPIRED' ELSE 'CURRENT' END;
END;
/

-- Action 4 (calculated value): trips per hour is filled from the headway
CREATE OR REPLACE TRIGGER trg_frequency_calc
BEFORE INSERT OR UPDATE OF Headway_secs ON Frequency
FOR EACH ROW
BEGIN
  IF :NEW.Headway_secs > 0 THEN
    :NEW.Trips_per_hour := ROUND(3600 / :NEW.Headway_secs, 2);
  ELSE
    :NEW.Trips_per_hour := NULL;
  END IF;
END;
/

-- Action 5 (alert at a limit): a headway above 30 minutes creates an alert for the planners
CREATE OR REPLACE TRIGGER trg_long_headway_alert
AFTER INSERT OR UPDATE OF Headway_secs ON Frequency
FOR EACH ROW
WHEN (NEW.Headway_secs > 1800)
BEGIN
  INSERT INTO Alert (Alert_id, Alert_type, Target_role, Message, Related_key)
  VALUES (seq_alert.NEXTVAL, 'LONG_HEADWAY', 'Agency Planner',
          'Trip ' || :NEW.Trip_id || ': a bus every ' || ROUND(:NEW.Headway_secs / 60) ||
          ' minutes is above the 30 minute limit.',
          :NEW.Trip_id);
END;
/

-- 4. Reading and closing alerts (role-checked, like every other action)
CREATE OR REPLACE PACKAGE pkg_alerts AS
  PROCEDURE show_open_alerts(p_user_id NUMBER);
  PROCEDURE mark_read(p_user_id NUMBER, p_alert_id NUMBER);
END pkg_alerts;
/

CREATE OR REPLACE PACKAGE BODY pkg_alerts AS

  PROCEDURE show_open_alerts(p_user_id NUMBER) IS
    l_role App_user.Role%TYPE := pkg_rules.get_role(p_user_id);   -- stops inactive or unknown users
    l_n    NUMBER := 0;
  BEGIN
    IF l_role = 'Commuter' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Access denied: role "Commuter" cannot read alerts.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('=== OPEN ALERTS ===');
    FOR rec IN (SELECT Alert_id, Alert_type, Message,
                       TO_CHAR(Created_at, 'YYYY-MM-DD HH24:MI') AS created
                FROM Alert
                WHERE Status = 'OPEN' AND (l_role = 'Administrator' OR Target_role = l_role)
                ORDER BY Alert_id) LOOP
      DBMS_OUTPUT.PUT_LINE('#' || rec.Alert_id || ' | ' || rec.created || ' | ' ||
                           rec.Alert_type || ' | ' || rec.Message);
      l_n := l_n + 1;
    END LOOP;
    IF l_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No open alert.');
    END IF;
  END show_open_alerts;

  PROCEDURE mark_read(p_user_id NUMBER, p_alert_id NUMBER) IS
    l_role App_user.Role%TYPE := pkg_rules.get_role(p_user_id);
  BEGIN
    IF l_role = 'Commuter' THEN
      RAISE_APPLICATION_ERROR(-20003, 'Access denied: role "Commuter" cannot close alerts.');
    END IF;
    UPDATE Alert SET Status = 'READ' WHERE Alert_id = p_alert_id AND Status = 'OPEN';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Open alert ' || p_alert_id || ' does not exist.');
    END IF;
    pkg_rules.log_audit('ALERT', TO_CHAR(p_alert_id), 'READ', 'OPEN', 'READ', TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed.');
  END mark_read;

END pkg_alerts;
/

-- 5. Apply the automatic actions once to rows that already exist
UPDATE Service_Calender SET End_date = End_date;
UPDATE Frequency SET Headway_secs = Headway_secs;
COMMIT;

--Tests 
SET SERVEROUTPUT ON
-- Action 1: reset the fare, then ask for a large increase. An alert for the regulator appears.
UPDATE Fare_Attribute SET Price = 500 WHERE Fare_id = 'F1';  COMMIT;
EXEC pkg_fares.request_fare_change(2, 'F1', 900);
EXEC pkg_alerts.show_open_alerts(3);

-- Action 2: a direct large increase is refused . Then the regulator approves, and it works.
UPDATE Fare_Attribute SET Price = 2000 WHERE Fare_id = 'F1';
DECLARE l_id NUMBER;
BEGIN
SELECT MAX(Request_id) INTO l_id FROM Fare_change_request;
pkg_fares.decide_fare_request(3, l_id, 'APPROVED');
END;
/

-- Action 3: an old service is flagged EXPIRED by itself.
INSERT INTO Service_Calender (Service_id, Start_date, End_date) VALUES ('S_2020', DATE '2020-01-01', DATE '2020-12-31');
SELECT Service_id, End_date, Service_flag FROM Service_Calender;   -- S_2020 shows EXPIRED
ROLLBACK;

-- Actions 4 and 5: a headway of 2400 seconds fills Trips_per_hour = 1.5 and creates an alert.
INSERT INTO Frequency (Trip_id, Start_secs, End_secs, Headway_secs) VALUES ('T1', 70000, 80000, 2400);
SELECT Trip_id, Headway_secs, Trips_per_hour FROM Frequency;
SELECT Alert_type, Message FROM Alert ORDER BY Alert_id;
ROLLBACK;
