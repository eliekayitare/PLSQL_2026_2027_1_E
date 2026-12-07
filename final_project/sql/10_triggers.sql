-- ===========================================
-- SCRIPT  : 10_triggers.sql
-- Phase   : 5 - automatic actions (T1 to T6) and history (H1 to H4)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_rentals_before
-- Table   : RENTALS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R5 (safety net), T1 fills duration_min
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_rentals_before
BEFORE INSERT OR UPDATE ON rentals
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        :NEW.started_at := NVL(:NEW.started_at, SYSTIMESTAMP);
        :NEW.status     := NVL(:NEW.status, 'ACTIVE');
    END IF;

    IF :NEW.ended_at IS NOT NULL THEN
        -- R5: a ride must end after it starts, even for a direct UPDATE
        IF :NEW.ended_at <= :NEW.started_at THEN
            pkg_errors.raise_error(pkg_errors.c_err_bad_ride_time,
                                   'rental ' || :NEW.rental_id || ' (blocked by trigger)');
        END IF;

        -- T1: calculated value, same function as the data load
        :NEW.duration_min := ROUND(pkg_data_load.duration_minutes(:NEW.started_at, :NEW.ended_at), 2);
    END IF;
END trg_rentals_before;
/

-- ===========================================
-- TRIGGER : trg_rentals_after
-- Table   : RENTALS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OF status
-- Rules   : T2 keeps bike status and station totals correct
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_rentals_after
AFTER INSERT OR UPDATE OF status ON rentals
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        -- bike leaves the station
        UPDATE bikes
        SET    status     = 'IN_USE',
               station_id = NULL
        WHERE  bike_id = :NEW.bike_id;

        UPDATE stations
        SET    docked_bikes = docked_bikes - 1
        WHERE  station_id = :NEW.start_station_id;

    ELSIF :OLD.status = 'ACTIVE' AND :NEW.status = 'COMPLETED' THEN
        -- bike is docked at the end station
        UPDATE bikes
        SET    status     = 'AVAILABLE',
               station_id = :NEW.end_station_id
        WHERE  bike_id = :NEW.bike_id;

        UPDATE stations
        SET    docked_bikes = docked_bikes + 1
        WHERE  station_id = :NEW.end_station_id;
    END IF;
END trg_rentals_after;
/

-- ===========================================
-- TRIGGER : trg_stations_alerts
-- Table   : STATIONS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF docked_bikes
-- Rules   : T3 alert when a station crosses its low-stock limit or becomes full
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_stations_alerts
AFTER UPDATE OF docked_bikes ON stations
FOR EACH ROW
BEGIN
    -- crossed down to the low-stock limit: open an alert
    IF :NEW.docked_bikes <= :NEW.low_stock_limit
       AND :OLD.docked_bikes > :OLD.low_stock_limit THEN
        INSERT INTO station_alerts (station_id, alert_type, message)
        VALUES (:NEW.station_id, 'LOW_STOCK',
                :NEW.station_name || ' is running low: ' || :NEW.docked_bikes ||
                ' bike(s) left (limit ' || :NEW.low_stock_limit || ')');

    -- back above the limit: close the open low-stock alerts
    ELSIF :NEW.docked_bikes > :NEW.low_stock_limit
          AND :OLD.docked_bikes <= :OLD.low_stock_limit THEN
        UPDATE station_alerts
        SET    is_resolved = 'Y'
        WHERE  station_id  = :NEW.station_id
        AND    alert_type  = 'LOW_STOCK'
        AND    is_resolved = 'N';
    END IF;

    -- became full: open an alert
    IF :NEW.docked_bikes >= :NEW.capacity
       AND :OLD.docked_bikes < :OLD.capacity THEN
        INSERT INTO station_alerts (station_id, alert_type, message)
        VALUES (:NEW.station_id, 'FULL',
                :NEW.station_name || ' is full: ' || :NEW.docked_bikes ||
                ' of ' || :NEW.capacity || ' docks used');

    ELSIF :NEW.docked_bikes < :NEW.capacity
          AND :OLD.docked_bikes >= :OLD.capacity THEN
        UPDATE station_alerts
        SET    is_resolved = 'Y'
        WHERE  station_id  = :NEW.station_id
        AND    alert_type  = 'FULL'
        AND    is_resolved = 'N';
    END IF;
END trg_stations_alerts;
/

-- ===========================================
-- TRIGGER : trg_bikes_guard
-- Table   : BIKES
-- Timing  : BEFORE | Level: ROW
-- Events  : UPDATE OF status
-- Rules   : R2 (safety net) - T4 blocks renting a BROKEN bike
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_bikes_guard
BEFORE UPDATE OF status ON bikes
FOR EACH ROW
BEGIN
    IF :OLD.status = 'BROKEN' AND :NEW.status = 'IN_USE' THEN
        pkg_errors.raise_error(pkg_errors.c_err_bike_broken,
                               'bike ' || :OLD.bike_code || ' (blocked by trigger)');
    END IF;

    :NEW.updated_at := SYSDATE;
END trg_bikes_guard;
/

-- ===========================================
-- TRIGGER : trg_repair_log_status
-- Table   : REPAIR_LOG
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT
-- Rules   : T5 the technician's log entry sets the bike status
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_repair_log_status
AFTER INSERT ON repair_log
FOR EACH ROW
BEGIN
    UPDATE bikes
    SET    status = CASE :NEW.action
                        WHEN 'BROKEN' THEN 'BROKEN'
                        ELSE 'AVAILABLE'
                    END
    WHERE  bike_id = :NEW.bike_id;
END trg_repair_log_status;
/

-- ===========================================
-- TRIGGER : trg_bikes_station_capacity
-- Table   : BIKES
-- Timing  : COMPOUND (AFTER EACH ROW + AFTER STATEMENT)
-- Events  : INSERT OR UPDATE OF station_id
-- Rules   : R4 (safety net) - T6 no station holds more bikes than docks
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Why compound: the check must COUNT rows in BIKES. A row-level trigger on BIKES
-- that reads BIKES raises ORA-04091 (mutating table). The row part only remembers
-- the stations touched; the statement part counts once the table is stable.
CREATE OR REPLACE TRIGGER trg_bikes_station_capacity
FOR INSERT OR UPDATE OF station_id ON bikes
COMPOUND TRIGGER
    TYPE t_station_set IS TABLE OF BOOLEAN INDEX BY VARCHAR2(20);
    g_stations t_station_set;

    AFTER EACH ROW IS
    BEGIN
        IF :NEW.station_id IS NOT NULL THEN
            g_stations(:NEW.station_id) := TRUE;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_id       stations.station_id%TYPE;
        v_parked   PLS_INTEGER;
        v_capacity stations.capacity%TYPE;
        v_name     stations.station_name%TYPE;
    BEGIN
        v_id := g_stations.FIRST;
        WHILE v_id IS NOT NULL LOOP
            SELECT COUNT(*) INTO v_parked
            FROM   bikes
            WHERE  station_id = v_id;

            SELECT capacity, station_name INTO v_capacity, v_name
            FROM   stations
            WHERE  station_id = v_id;

            IF v_parked > v_capacity THEN
                g_stations.DELETE;
                pkg_errors.raise_error(pkg_errors.c_err_station_full,
                                       v_name || ' would hold ' || v_parked || ' bikes for ' ||
                                       v_capacity || ' docks (blocked by trigger)');
            END IF;

            v_id := g_stations.NEXT(v_id);
        END LOOP;
        g_stations.DELETE;
    END AFTER STATEMENT;
END trg_bikes_station_capacity;
/

-- ===========================================
-- TRIGGER : trg_audit_app_users
-- Table   : APP_USERS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : H1 history of accounts
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_audit_app_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
DECLARE
    v_action audit_log.action%TYPE;
    v_old    audit_log.old_value%TYPE;
    v_new    audit_log.new_value%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF NOT INSERTING THEN
        v_old := 'username=' || :OLD.username || '; role_id=' || :OLD.role_id ||
                 '; active=' || :OLD.is_active;
    END IF;
    IF NOT DELETING THEN
        v_new := 'username=' || :NEW.username || '; role_id=' || :NEW.role_id ||
                 '; active=' || :NEW.is_active;
    END IF;

    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    VALUES ('APP_USERS', v_action, NVL(:NEW.user_id, :OLD.user_id),
            v_old, v_new, pkg_security.get_current_user);
END trg_audit_app_users;
/

-- ===========================================
-- TRIGGER : trg_audit_stations
-- Table   : STATIONS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR DELETE OR UPDATE OF capacity, docked_bikes, low_stock_limit, is_active
-- Rules   : H2 history of stations
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_audit_stations
AFTER INSERT OR DELETE OR UPDATE OF capacity, docked_bikes, low_stock_limit, is_active ON stations
FOR EACH ROW
DECLARE
    v_action audit_log.action%TYPE;
    v_old    audit_log.old_value%TYPE;
    v_new    audit_log.new_value%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF NOT INSERTING THEN
        v_old := 'capacity=' || :OLD.capacity || '; docked=' || :OLD.docked_bikes ||
                 '; low_limit=' || :OLD.low_stock_limit || '; active=' || :OLD.is_active;
    END IF;
    IF NOT DELETING THEN
        v_new := 'capacity=' || :NEW.capacity || '; docked=' || :NEW.docked_bikes ||
                 '; low_limit=' || :NEW.low_stock_limit || '; active=' || :NEW.is_active;
    END IF;

    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    VALUES ('STATIONS', v_action, NVL(:NEW.station_id, :OLD.station_id),
            v_old, v_new, pkg_security.get_current_user);
END trg_audit_stations;
/

-- ===========================================
-- TRIGGER : trg_audit_bikes
-- Table   : BIKES
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : H3 history of bikes
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_audit_bikes
AFTER INSERT OR UPDATE OR DELETE ON bikes
FOR EACH ROW
DECLARE
    v_action audit_log.action%TYPE;
    v_old    audit_log.old_value%TYPE;
    v_new    audit_log.new_value%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF NOT INSERTING THEN
        v_old := 'code=' || :OLD.bike_code || '; status=' || :OLD.status ||
                 '; station=' || NVL(:OLD.station_id, '-');
    END IF;
    IF NOT DELETING THEN
        v_new := 'code=' || :NEW.bike_code || '; status=' || :NEW.status ||
                 '; station=' || NVL(:NEW.station_id, '-');
    END IF;

    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    VALUES ('BIKES', v_action, NVL(:NEW.bike_id, :OLD.bike_id),
            v_old, v_new, pkg_security.get_current_user);
END trg_audit_bikes;
/

-- ===========================================
-- TRIGGER : trg_audit_rentals
-- Table   : RENTALS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : H4 history of rentals
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_audit_rentals
AFTER INSERT OR UPDATE OR DELETE ON rentals
FOR EACH ROW
DECLARE
    v_action audit_log.action%TYPE;
    v_old    audit_log.old_value%TYPE;
    v_new    audit_log.new_value%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF NOT INSERTING THEN
        v_old := 'status=' || :OLD.status || '; bike_id=' || :OLD.bike_id ||
                 '; from=' || :OLD.start_station_id || '; to=' || NVL(:OLD.end_station_id, '-');
    END IF;
    IF NOT DELETING THEN
        v_new := 'status=' || :NEW.status || '; bike_id=' || :NEW.bike_id ||
                 '; from=' || :NEW.start_station_id || '; to=' || NVL(:NEW.end_station_id, '-') ||
                 '; minutes=' || NVL(TO_CHAR(:NEW.duration_min), '-');
    END IF;

    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
    VALUES ('RENTALS', v_action, NVL(:NEW.rental_id, :OLD.rental_id),
            v_old, v_new, pkg_security.get_current_user);
END trg_audit_rentals;
/

-- all triggers: must be 10, all ENABLED and VALID
SELECT t.trigger_name, t.table_name, t.trigger_type, t.status, o.status AS object_status
FROM   user_triggers t
JOIN   user_objects  o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
ORDER  BY t.table_name, t.trigger_name;