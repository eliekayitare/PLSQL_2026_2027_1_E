-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- File         : 06_views_and_interface.sql
-- Project      : GymPulse Rwanda (INSY 8311 Final Project)
-- Purpose      : Read-only analytical views & DBMS_OUTPUT end-user interface
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ----------------------------------------------------------------------------
-- 1. Read-Only Analytical Views (Safe for Reporting & AI Q&A)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_gp_member_summary AS
SELECT m.member_id,
       m.full_name,
       m.gender,
       m.age,
       m.member_status,
       t.tier_name,
       t.monthly_fee_rwf,
       NVL(tr.trainer_name, 'Unassigned') AS trainer_name,
       m.visit_per_week,
       m.avg_time_in_gym,
       m.uses_sauna,
       m.drink_abo,
       m.membership_start_date,
       m.membership_end_date,
       COUNT(s.session_id) AS logged_sessions,
       NVL(SUM(s.calories_burned), 0) AS total_calories_burned
FROM   gp_members m
JOIN   gp_membership_tiers t ON m.tier_id = t.tier_id
LEFT   JOIN gp_trainers tr ON m.trainer_id = tr.trainer_id
LEFT   JOIN gp_workout_sessions s ON m.member_id = s.member_id
GROUP  BY m.member_id, m.full_name, m.gender, m.age, m.member_status,
          t.tier_name, t.monthly_fee_rwf, tr.trainer_name,
          m.visit_per_week, m.avg_time_in_gym, m.uses_sauna, m.drink_abo,
          m.membership_start_date, m.membership_end_date
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_gp_class_utilization AS
SELECT c.class_id,
       c.class_name,
       c.schedule_day,
       NVL(tr.trainer_name, 'Unassigned') AS trainer_name,
       c.max_capacity,
       c.booked_count,
       (c.max_capacity - c.booked_count) AS spots_remaining,
       ROUND((c.booked_count / NULLIF(c.max_capacity, 0)) * 100, 1) AS fill_pct,
       CASE
           WHEN c.booked_count >= c.max_capacity THEN 'FULL'
           ELSE 'AVAILABLE'
       END AS availability_status
FROM   gp_group_classes c
LEFT   JOIN gp_trainers tr ON c.trainer_id = tr.trainer_id
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_gp_equipment_health AS
SELECT equipment_id,
       equipment_name,
       category,
       usage_hours,
       maintenance_thresh,
       (maintenance_thresh - usage_hours) AS hours_until_maintenance,
       equip_status
FROM   gp_equipment
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_gp_audit_activity AS
SELECT audit_id,
       actor_user,
       actor_role,
       table_name,
       record_id,
       action_type,
       old_value,
       new_value,
       event_time
FROM   gp_audit_log
WITH READ ONLY;

-- ----------------------------------------------------------------------------
-- 2. End-User Interface Package (Formatted DBMS_OUTPUT Actions)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE gp_portal_pkg AS
    PROCEDURE pr_show_member_card (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );

    PROCEDURE pr_book_class (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_class_id       IN NUMBER,
        p_booking_date   IN DATE DEFAULT TRUNC(SYSDATE),
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );

    PROCEDURE pr_cancel_booking (
        p_actor_username IN VARCHAR2,
        p_booking_id     IN NUMBER,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );

    PROCEDURE pr_show_system_snapshot (
        p_actor_username IN VARCHAR2,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    );
END gp_portal_pkg;
/

CREATE OR REPLACE PACKAGE BODY gp_portal_pkg AS

    PROCEDURE pr_show_member_card (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
        r_mem vw_gp_member_summary%ROWTYPE;
    BEGIN
        gp_access_pkg.pr_verify_access(
            p_username      => p_actor_username,
            p_allowed_roles => 'GYM_MEMBER,FITNESS_TRAINER,GYM_ADMIN',
            p_channel       => p_channel
        );

        SELECT *
        INTO   r_mem
        FROM   vw_gp_member_summary
        WHERE  member_id = p_member_id;

        DBMS_OUTPUT.PUT_LINE('=== GYMPULSE RWANDA MEMBER CARD ===');
        DBMS_OUTPUT.PUT_LINE('Member ID   : ' || r_mem.member_id || ' | Name: ' || r_mem.full_name);
        DBMS_OUTPUT.PUT_LINE('Status      : ' || r_mem.member_status || ' | Tier: ' || r_mem.tier_name ||
                             ' (' || TO_CHAR(r_mem.monthly_fee_rwf, '999,999,990') || ' RWF/mo)');
        DBMS_OUTPUT.PUT_LINE('Trainer     : ' || r_mem.trainer_name || ' | Weekly Visits: ' || r_mem.visit_per_week);
        DBMS_OUTPUT.PUT_LINE('Valid Dates : ' || TO_CHAR(r_mem.membership_start_date, 'YYYY-MM-DD') ||
                             ' to ' || TO_CHAR(r_mem.membership_end_date, 'YYYY-MM-DD'));
        DBMS_OUTPUT.PUT_LINE('Sessions    : ' || r_mem.logged_sessions ||
                             ' | Total Calories: ' || r_mem.total_calories_burned);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Notice: No member found with ID ' || p_member_id || '.');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Error [' || SQLCODE || ']: ' || SQLERRM);
            RAISE;
    END pr_show_member_card;

    PROCEDURE pr_book_class (
        p_actor_username IN VARCHAR2,
        p_member_id      IN NUMBER,
        p_class_id       IN NUMBER,
        p_booking_date   IN DATE DEFAULT TRUNC(SYSDATE),
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
        v_booking_id NUMBER;
    BEGIN
        gp_access_pkg.pr_verify_access(
            p_username      => p_actor_username,
            p_allowed_roles => 'GYM_MEMBER,FITNESS_TRAINER,GYM_ADMIN',
            p_channel       => p_channel
        );

        v_booking_id := gp_booking_seq.NEXTVAL;

        INSERT INTO gp_class_bookings (
            booking_id, class_id, member_id, booking_date, booking_status
        ) VALUES (
            v_booking_id, p_class_id, p_member_id, NVL(p_booking_date, TRUNC(SYSDATE)), 'BOOKED'
        );

        DBMS_OUTPUT.PUT_LINE('Success: Booking #' || v_booking_id ||
                             ' confirmed for member ' || p_member_id ||
                             ' in class ' || p_class_id || '.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Booking Failed [' || SQLCODE || ']: ' || SQLERRM);
            RAISE;
    END pr_book_class;

    PROCEDURE pr_cancel_booking (
        p_actor_username IN VARCHAR2,
        p_booking_id     IN NUMBER,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
    BEGIN
        gp_access_pkg.pr_verify_access(
            p_username      => p_actor_username,
            p_allowed_roles => 'GYM_MEMBER,FITNESS_TRAINER,GYM_ADMIN',
            p_channel       => p_channel
        );

        UPDATE gp_class_bookings
        SET    booking_status = 'CANCELLED'
        WHERE  booking_id = p_booking_id;

        IF SQL%ROWCOUNT = 0 THEN
            DBMS_OUTPUT.PUT_LINE('Notice: Booking #' || p_booking_id || ' was not found.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Success: Booking #' || p_booking_id || ' marked as CANCELLED.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Cancel Failed [' || SQLCODE || ']: ' || SQLERRM);
            RAISE;
    END pr_cancel_booking;

    PROCEDURE pr_show_system_snapshot (
        p_actor_username IN VARCHAR2,
        p_channel        IN VARCHAR2 DEFAULT 'SQL_DEVELOPER'
    ) IS
        v_members   NUMBER;
        v_active    NUMBER;
        v_classes   NUMBER;
        v_maint_eq  NUMBER;
        v_audits    NUMBER;
    BEGIN
        gp_access_pkg.pr_verify_access(
            p_username      => p_actor_username,
            p_allowed_roles => 'FITNESS_TRAINER,GYM_ADMIN',
            p_channel       => p_channel
        );

        SELECT COUNT(*), COUNT(CASE WHEN member_status = 'ACTIVE' THEN 1 END)
        INTO   v_members, v_active
        FROM   vw_gp_member_summary;

        SELECT COUNT(*) INTO v_classes FROM vw_gp_class_utilization;

        SELECT COUNT(*)
        INTO   v_maint_eq
        FROM   vw_gp_equipment_health
        WHERE  equip_status <> 'OPERATIONAL';

        SELECT COUNT(*) INTO v_audits FROM vw_gp_audit_activity;

        DBMS_OUTPUT.PUT_LINE('=== GYMPULSE RWANDA SYSTEM SNAPSHOT ===');
        DBMS_OUTPUT.PUT_LINE('Total Members       : ' || v_members || ' (Active: ' || v_active || ')');
        DBMS_OUTPUT.PUT_LINE('Group Classes       : ' || v_classes);
        DBMS_OUTPUT.PUT_LINE('Equipment Alerts    : ' || v_maint_eq);
        DBMS_OUTPUT.PUT_LINE('Audit Log Entries   : ' || v_audits);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Snapshot Error [' || SQLCODE || ']: ' || SQLERRM);
            RAISE;
    END pr_show_system_snapshot;

END gp_portal_pkg;
/

-- Verify views and package compilation
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN (
    'VW_GP_MEMBER_SUMMARY',
    'VW_GP_CLASS_UTILIZATION',
    'VW_GP_EQUIPMENT_HEALTH',
    'VW_GP_AUDIT_ACTIVITY',
    'GP_PORTAL_PKG'
)
ORDER  BY object_type, object_name;