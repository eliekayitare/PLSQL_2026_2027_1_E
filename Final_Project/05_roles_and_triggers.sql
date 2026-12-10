-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- File         : 05_roles_and_triggers.sql
-- Project      : GymPulse Rwanda (INSY 8311 Final Project)
-- Purpose      : Role/account-status access control & 4 additional triggers
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ----------------------------------------------------------------------------
-- 1. Role & Account Status Enforcement Package
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE gp_access_pkg AS
    PROCEDURE pr_verify_access (
        p_username      IN VARCHAR2,
        p_allowed_roles IN VARCHAR2,
        p_channel       IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );

    PROCEDURE pr_set_user_status (
        p_actor_username  IN VARCHAR2,
        p_target_user_id  IN NUMBER,
        p_new_status      IN VARCHAR2,
        p_channel         IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );

    PROCEDURE pr_log_workout_session (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_trainer_id     IN NUMBER,
        p_workout_type   IN VARCHAR2,
        p_duration_mins  IN NUMBER,
        p_calories       IN NUMBER DEFAULT NULL,
        p_notes          IN VARCHAR2 DEFAULT NULL,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );
END gp_access_pkg;
/

CREATE OR REPLACE PACKAGE BODY gp_access_pkg AS

    PROCEDURE pr_log_denied (
        p_username IN VARCHAR2,
        p_role     IN VARCHAR2,
        p_reason   IN VARCHAR2,
        p_channel  IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO gp_audit_log (
            audit_id, actor_user, actor_role, table_name, record_id,
            action_type, old_value, new_value, event_time
        ) VALUES (
            gp_audit_seq.NEXTVAL,
            NVL(p_username, USER),
            NVL(p_role, 'UNKNOWN'),
            'GP_USERS',
            p_username,
            'ACCESS_DENIED',
            NULL,
            'Channel=' || NVL(p_channel, 'SQL_DEVELOPER') || ';Reason=' || SUBSTR(p_reason, 1, 300),
            SYSTIMESTAMP
        );
    END pr_log_denied;

    PROCEDURE pr_verify_access (
        p_username      IN VARCHAR2,
        p_allowed_roles IN VARCHAR2,
        p_channel       IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
        v_role   gp_users.role_name%TYPE;
        v_status gp_users.account_status%TYPE;
        v_norm_roles VARCHAR2(200) := ',' || UPPER(REPLACE(p_allowed_roles, ' ', '')) || ',';
    BEGIN
        SELECT role_name, account_status
        INTO   v_role, v_status
        FROM   gp_users
        WHERE  UPPER(username) = UPPER(TRIM(p_username));

        IF v_status <> 'ACTIVE' THEN
            pr_log_denied(p_username, v_role, 'Account status is ' || v_status, p_channel);
            RAISE_APPLICATION_ERROR(
                -20101,
                'Access denied [' || NVL(p_channel, 'SQL_DEVELOPER') || ']: account "' ||
                p_username || '" is ' || v_status || ' and cannot perform actions.'
            );
        END IF;

        IF INSTR(v_norm_roles, ',' || UPPER(v_role) || ',') = 0 THEN
            pr_log_denied(p_username, v_role, 'Role not permitted (' || p_allowed_roles || ')', p_channel);
            RAISE_APPLICATION_ERROR(
                -20103,
                'Access denied [' || NVL(p_channel, 'SQL_DEVELOPER') || ']: role "' ||
                v_role || '" is not authorized for this action.'
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_denied(p_username, NULL, 'User account not found', p_channel);
            RAISE_APPLICATION_ERROR(
                -20102,
                'Access denied [' || NVL(p_channel, 'SQL_DEVELOPER') || ']: user "' ||
                NVL(p_username, '<NULL>') || '" does not exist.'
            );
    END pr_verify_access;

    PROCEDURE pr_set_user_status (
        p_actor_username  IN VARCHAR2,
        p_target_user_id  IN NUMBER,
        p_new_status      IN VARCHAR2,
        p_channel         IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
        v_old_status gp_users.account_status%TYPE;
    BEGIN
        pr_verify_access(p_actor_username, 'GYM_ADMIN', p_channel);

        SELECT account_status
        INTO   v_old_status
        FROM   gp_users
        WHERE  user_id = p_target_user_id;

        UPDATE gp_users
        SET    account_status = UPPER(TRIM(p_new_status))
        WHERE  user_id = p_target_user_id;

        INSERT INTO gp_audit_log (
            audit_id, actor_user, actor_role, table_name, record_id,
            action_type, old_value, new_value, event_time
        ) VALUES (
            gp_audit_seq.NEXTVAL, p_actor_username, 'GYM_ADMIN', 'GP_USERS',
            TO_CHAR(p_target_user_id), 'STATUS_CHANGE',
            'Status=' || v_old_status,
            'Status=' || UPPER(TRIM(p_new_status)) || ';Channel=' || NVL(p_channel, 'SQL_DEVELOPER'),
            SYSTIMESTAMP
        );
    END pr_set_user_status;

    PROCEDURE pr_log_workout_session (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_trainer_id     IN NUMBER,
        p_workout_type   IN VARCHAR2,
        p_duration_mins  IN NUMBER,
        p_calories       IN NUMBER DEFAULT NULL,
        p_notes          IN VARCHAR2 DEFAULT NULL,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
    BEGIN
        pr_verify_access(p_actor_username, 'FITNESS_TRAINER,GYM_ADMIN', p_channel);

        INSERT INTO gp_workout_sessions (
            session_id, member_id, trainer_id, session_date,
            workout_type, duration_mins, calories_burned, notes
        ) VALUES (
            gp_session_seq.NEXTVAL, p_member_id, p_trainer_id, TRUNC(SYSDATE),
            p_workout_type, p_duration_mins, NVL(p_calories, 0), p_notes
        );
    END pr_log_workout_session;

END gp_access_pkg;
/

-- ----------------------------------------------------------------------------
-- 2. Trigger Action 1: Guard Class Bookings & Maintain Class Booked Count
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_gp_booking_guard_and_count
BEFORE INSERT OR UPDATE OR DELETE ON gp_class_bookings
FOR EACH ROW
DECLARE
    v_member_status gp_members.member_status%TYPE;
    v_end_date      gp_members.membership_end_date%TYPE;
    v_max_cap       gp_group_classes.max_capacity%TYPE;
    v_booked_cnt    gp_group_classes.booked_count%TYPE;
BEGIN
    IF INSERTING THEN
        SELECT member_status, membership_end_date
        INTO   v_member_status, v_end_date
        FROM   gp_members
        WHERE  member_id = :NEW.member_id;

        IF v_member_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20201,
                'Booking blocked: member ' || :NEW.member_id || ' status is ' || v_member_status || '.'
            );
        END IF;

        IF v_end_date < NVL(:NEW.booking_date, TRUNC(SYSDATE)) THEN
            RAISE_APPLICATION_ERROR(
                -20202,
                'Booking blocked: member ' || :NEW.member_id || ' membership expired on ' ||
                TO_CHAR(v_end_date, 'YYYY-MM-DD') || '.'
            );
        END IF;

        SELECT max_capacity, booked_count
        INTO   v_max_cap, v_booked_cnt
        FROM   gp_group_classes
        WHERE  class_id = :NEW.class_id;

        IF NVL(:NEW.booking_status, 'BOOKED') = 'BOOKED' THEN
            IF v_booked_cnt >= v_max_cap THEN
                RAISE_APPLICATION_ERROR(
                    -20203,
                    'Booking blocked: class ' || :NEW.class_id || ' is full (' ||
                    v_booked_cnt || '/' || v_max_cap || ').'
                );
            END IF;

            UPDATE gp_group_classes
            SET    booked_count = booked_count + 1
            WHERE  class_id = :NEW.class_id;
        END IF;

    ELSIF UPDATING THEN
        IF :OLD.booking_status = 'BOOKED' AND :NEW.booking_status = 'CANCELLED' THEN
            UPDATE gp_group_classes
            SET    booked_count = GREATEST(0, booked_count - 1)
            WHERE  class_id = :NEW.class_id;
        ELSIF :OLD.booking_status <> 'BOOKED' AND :NEW.booking_status = 'BOOKED' THEN
            SELECT max_capacity, booked_count
            INTO   v_max_cap, v_booked_cnt
            FROM   gp_group_classes
            WHERE  class_id = :NEW.class_id;

            IF v_booked_cnt >= v_max_cap THEN
                RAISE_APPLICATION_ERROR(-20203, 'Booking blocked: class ' || :NEW.class_id || ' is full.');
            END IF;

            UPDATE gp_group_classes
            SET    booked_count = booked_count + 1
            WHERE  class_id = :NEW.class_id;
        END IF;

    ELSIF DELETING THEN
        IF :OLD.booking_status = 'BOOKED' THEN
            UPDATE gp_group_classes
            SET    booked_count = GREATEST(0, booked_count - 1)
            WHERE  class_id = :OLD.class_id;
        END IF;
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 3. Trigger Action 2: Automatic Equipment Maintenance Flag & Alert Log
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_gp_equipment_maint_alert
BEFORE INSERT OR UPDATE OF usage_hours, maintenance_thresh ON gp_equipment
FOR EACH ROW
BEGIN
    IF :NEW.usage_hours >= :NEW.maintenance_thresh
       AND :NEW.equip_status = 'OPERATIONAL'
    THEN
        :NEW.equip_status := 'MAINTENANCE_NEEDED';

        INSERT INTO gp_audit_log (
            audit_id, actor_user, actor_role, table_name, record_id,
            action_type, old_value, new_value, event_time
        ) VALUES (
            gp_audit_seq.NEXTVAL, USER, 'DB_TRIGGER', 'GP_EQUIPMENT',
            TO_CHAR(:NEW.equipment_id), 'AUTO_MAINT_FLAG',
            'Status=OPERATIONAL;Hours=' || :NEW.usage_hours,
            'Status=MAINTENANCE_NEEDED;Thresh=' || :NEW.maintenance_thresh,
            SYSTIMESTAMP
        );
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 4. Trigger Action 3: Automatic Expired Membership Status Enforcement
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_gp_member_expired_guard
BEFORE UPDATE OF member_status, membership_end_date ON gp_members
FOR EACH ROW
BEGIN
    IF :NEW.membership_end_date < TRUNC(SYSDATE) AND :NEW.member_status = 'ACTIVE' THEN
        :NEW.member_status := 'EXPIRED';

        INSERT INTO gp_audit_log (
            audit_id, actor_user, actor_role, table_name, record_id,
            action_type, old_value, new_value, event_time
        ) VALUES (
            gp_audit_seq.NEXTVAL, USER, 'DB_TRIGGER', 'GP_MEMBERS',
            TO_CHAR(:NEW.member_id), 'AUTO_EXPIRED_STATUS',
            'Status=ACTIVE;End=' || TO_CHAR(:NEW.membership_end_date, 'YYYY-MM-DD'),
            'Status=EXPIRED;AsOf=' || TO_CHAR(TRUNC(SYSDATE), 'YYYY-MM-DD'),
            SYSTIMESTAMP
        );
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 5. Trigger Action 4: Automatic Calorie Calculation on Workout Sessions
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_gp_session_calorie_calc
BEFORE INSERT OR UPDATE OF duration_mins, workout_type, calories_burned ON gp_workout_sessions
FOR EACH ROW
DECLARE
    v_rate NUMBER(4,1);
BEGIN
    IF :NEW.calories_burned IS NULL OR :NEW.calories_burned = 0 THEN
        v_rate := CASE :NEW.workout_type
                      WHEN 'HIIT'     THEN 11.5
                      WHEN 'Cardio'   THEN 9.5
                      WHEN 'Aerobic'  THEN 8.0
                      WHEN 'Strength' THEN 6.5
                      WHEN 'Yoga'     THEN 4.0
                      ELSE 3.5
                  END;
        :NEW.calories_burned := ROUND(:NEW.duration_mins * v_rate, 1);

        INSERT INTO gp_audit_log (
            audit_id, actor_user, actor_role, table_name, record_id,
            action_type, old_value, new_value, event_time
        ) VALUES (
            gp_audit_seq.NEXTVAL, USER, 'DB_TRIGGER', 'GP_WORKOUT_SESSIONS',
            TO_CHAR(:NEW.session_id), 'AUTO_CALORIE_CALC',
            'Calories=0/NULL;Type=' || :NEW.workout_type || ';Mins=' || :NEW.duration_mins,
            'Calories=' || :NEW.calories_burned,
            SYSTIMESTAMP
        );
    END IF;
END;
/

-- Verify all objects in schema are VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN (
    'GP_ACCESS_PKG',
    'TRG_GP_BOOKING_GUARD_AND_COUNT',
    'TRG_GP_EQUIPMENT_MAINT_ALERT',
    'TRG_GP_MEMBER_EXPIRED_GUARD',
    'TRG_GP_SESSION_CALORIE_CALC'
)
ORDER  BY object_type, object_name;