SET DEFINE OFF
-- =====================================================================
-- File    : 06_triggers.sql
-- Purpose : Automatic actions (7) + history/audit triggers (6).
--
--  AUTOMATIC ACTIONS
--   A1 trg_cp_fill_yield          fills crop_production.yield_kg_ha = kg / plot area
--   A2 trg_plots_farmer_totals    keeps farmers.plot_count and total_area_ha up to date
--   A3 trg_phe_block_rules        BLOCKS post-harvest events that break BR5/BR6/date rules,
--                                 even when typed directly in SQL Developer
--   A4 trg_phe_loss_alert         loss rate > 20%  ->  creates a LOSS_RATE alert (BR7)
--   A5 trg_phe_flag_production    loss rate > 20%  ->  production status becomes FLAGGED
--   A6 trg_etl_yield_drop_alert   when an ETL run COMPLETES, NISR yields that dropped
--                                 > 30% vs the same season last year create YIELD_DROP alerts
--   A7 trg_users_last_admin       BLOCKS deactivating / demoting / deleting the last active ADMIN
--   A8 trg_alerts_review_stamp    fills reviewed_at / reviewed_by, blocks re-opening a CLOSED alert
--
--  HISTORY (who / what / when) : trg_audit_* on 6 tables -> AUDIT_LOG
--
--  Compound triggers are used where the trigger must read the same table it
--  fires on; this avoids ORA-04091 (mutating table) for multi-row statements.
-- =====================================================================

-- A1 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_cp_fill_yield
BEFORE INSERT OR UPDATE OF harvest_qty_kg, plot_id ON crop_production
FOR EACH ROW
DECLARE
    v_area plots.area_ha%TYPE;
BEGIN
    SELECT area_ha INTO v_area FROM plots WHERE plot_id = :NEW.plot_id;
    :NEW.yield_kg_ha := ROUND(:NEW.harvest_qty_kg / v_area, 2);
END;
/

-- A2 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_plots_farmer_totals
FOR INSERT OR UPDATE OF area_ha, farmer_id OR DELETE ON plots
COMPOUND TRIGGER
    TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_farmers t_ids;

    AFTER EACH ROW IS
    BEGIN
        IF :NEW.farmer_id IS NOT NULL THEN g_farmers(g_farmers.COUNT + 1) := :NEW.farmer_id; END IF;
        IF :OLD.farmer_id IS NOT NULL THEN g_farmers(g_farmers.COUNT + 1) := :OLD.farmer_id; END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        FORALL i IN 1 .. g_farmers.COUNT
            UPDATE farmers f
               SET f.plot_count    = (SELECT COUNT(*)            FROM plots p WHERE p.farmer_id = f.farmer_id),
                   f.total_area_ha = (SELECT NVL(SUM(area_ha), 0) FROM plots p WHERE p.farmer_id = f.farmer_id)
             WHERE f.farmer_id = g_farmers(i);
        g_farmers.DELETE;
    END AFTER STATEMENT;
END trg_plots_farmer_totals;
/

-- A3 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_phe_block_rules
FOR INSERT OR UPDATE ON post_harvest_events
COMPOUND TRIGGER
    TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_prod t_ids;

    BEFORE EACH ROW IS
        v_harvest_date crop_production.harvest_date%TYPE;
        v_status       crop_production.production_status%TYPE;
    BEGIN
        SELECT harvest_date, production_status INTO v_harvest_date, v_status
          FROM crop_production WHERE production_id = :NEW.production_id;
        IF :NEW.event_date < v_harvest_date THEN
            RAISE_APPLICATION_ERROR(-20018, 'Blocked by trigger: event date ' || TO_CHAR(:NEW.event_date, 'DD-Mon-YYYY') ||
                ' is before the harvest date ' || TO_CHAR(v_harvest_date, 'DD-Mon-YYYY') || '.');
        END IF;
        IF v_status = 'REJECTED' THEN
            RAISE_APPLICATION_ERROR(-20019, 'Blocked by trigger: production ' || :NEW.production_id || ' was REJECTED.');
        END IF;
        g_prod(g_prod.COUNT + 1) := :NEW.production_id;
    END BEFORE EACH ROW;

    AFTER STATEMENT IS
        v_harvest NUMBER; v_sold NUMBER; v_lost NUMBER; v_total NUMBER;
    BEGIN
        FOR i IN 1 .. g_prod.COUNT LOOP
            SELECT MAX(cp.harvest_qty_kg),
                   NVL(SUM(CASE WHEN e.event_type = 'SALE' THEN e.quantity_kg END), 0),
                   NVL(SUM(CASE WHEN e.event_type = 'LOSS' THEN e.quantity_kg END), 0),
                   NVL(SUM(e.quantity_kg), 0)
              INTO v_harvest, v_sold, v_lost, v_total
              FROM crop_production cp
              LEFT JOIN post_harvest_events e ON e.production_id = cp.production_id
             WHERE cp.production_id = g_prod(i);

            IF v_lost > v_harvest THEN
                g_prod.DELETE;
                RAISE_APPLICATION_ERROR(-20015, 'Blocked by trigger (BR5): losses ' || v_lost || ' kg exceed harvest ' || v_harvest || ' kg.');
            ELSIF v_sold + v_lost > v_harvest THEN
                g_prod.DELETE;
                RAISE_APPLICATION_ERROR(-20016, 'Blocked by trigger (BR6): sold + lost ' || (v_sold + v_lost) || ' kg exceed harvest ' || v_harvest || ' kg.');
            ELSIF v_total > v_harvest THEN
                g_prod.DELETE;
                RAISE_APPLICATION_ERROR(-20017, 'Blocked by trigger: sold + lost + stored ' || v_total || ' kg exceed harvest ' || v_harvest || ' kg.');
            END IF;
        END LOOP;
        g_prod.DELETE;
    END AFTER STATEMENT;
END trg_phe_block_rules;
/

-- A4 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_phe_loss_alert
FOR INSERT OR UPDATE OF quantity_kg, event_type ON post_harvest_events
COMPOUND TRIGGER
    TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_prod t_ids;

    AFTER EACH ROW IS
    BEGIN
        IF :NEW.event_type = 'LOSS' THEN
            g_prod(g_prod.COUNT + 1) := :NEW.production_id;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_rate     NUMBER;
        v_open     NUMBER;
        v_district NUMBER;
        v_crop     NUMBER;
        v_season   NUMBER;
    BEGIN
        FOR i IN 1 .. g_prod.COUNT LOOP
            v_rate := agri_ops_pkg.loss_rate_pct(g_prod(i));
            IF v_rate > 20 THEN
                SELECT COUNT(*) INTO v_open FROM alerts
                 WHERE production_id = g_prod(i) AND alert_type = 'LOSS_RATE' AND alert_status <> 'CLOSED';
                IF v_open = 0 THEN
                    SELECT p.district_id, cp.crop_id, cp.season_id INTO v_district, v_crop, v_season
                      FROM crop_production cp JOIN plots p ON p.plot_id = cp.plot_id
                     WHERE cp.production_id = g_prod(i);
                    INSERT INTO alerts (alert_type, severity, district_id, crop_id, season_id, production_id,
                                        metric_value, message)
                    VALUES ('LOSS_RATE', CASE WHEN v_rate > 40 THEN 'HIGH' ELSE 'MEDIUM' END,
                            v_district, v_crop, v_season, g_prod(i), v_rate,
                            'Post-harvest loss of ' || v_rate || '% on production ' || g_prod(i) ||
                            ' is above the 20% limit. Agricultural officer must review.');
                ELSE   -- keep one alert per record, just refresh the value
                    UPDATE alerts SET metric_value = v_rate,
                           severity = CASE WHEN v_rate > 40 THEN 'HIGH' ELSE 'MEDIUM' END
                     WHERE production_id = g_prod(i) AND alert_type = 'LOSS_RATE' AND alert_status <> 'CLOSED';
                END IF;
            END IF;
        END LOOP;
        g_prod.DELETE;
    END AFTER STATEMENT;
END trg_phe_loss_alert;
/

-- A5 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_phe_flag_production
FOR INSERT OR UPDATE OF quantity_kg, event_type ON post_harvest_events
COMPOUND TRIGGER
    TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_prod t_ids;

    AFTER EACH ROW IS
    BEGIN
        IF :NEW.event_type = 'LOSS' THEN
            g_prod(g_prod.COUNT + 1) := :NEW.production_id;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        FOR i IN 1 .. g_prod.COUNT LOOP
            IF agri_ops_pkg.loss_rate_pct(g_prod(i)) > 20 THEN
                UPDATE crop_production
                   SET production_status = 'FLAGGED'
                 WHERE production_id = g_prod(i)
                   AND production_status IN ('PENDING','VERIFIED');
            END IF;
        END LOOP;
        g_prod.DELETE;
    END AFTER STATEMENT;
END trg_phe_flag_production;
/

-- A6 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_etl_yield_drop_alert
AFTER UPDATE OF run_status ON etl_load_runs
FOR EACH ROW
WHEN (NEW.run_status = 'COMPLETED' AND OLD.run_status = 'RUNNING')
BEGIN
    INSERT INTO alerts (alert_type, severity, district_id, crop_id, season_id, metric_value, message)
    SELECT 'YIELD_DROP',
           CASE WHEN drop_pct >= 50 THEN 'HIGH' ELSE 'MEDIUM' END,
           district_id, crop_id, season_id, drop_pct,
           district_name || ': ' || crop_name || ' yield in Season ' || season_code || ' ' || survey_year ||
           ' fell ' || drop_pct || '% (' || ROUND(prev_yield) || ' -> ' || ROUND(cur_yield) || ' kg/ha).'
      FROM (SELECT cur.district_id, cur.crop_id, cur.season_id, d.district_name, c.crop_name,
                   s.season_code, s.survey_year, cur.yield_kg_ha cur_yield, prv.yield_kg_ha prev_yield,
                   ROUND((prv.yield_kg_ha - cur.yield_kg_ha) / prv.yield_kg_ha * 100, 1) drop_pct
              FROM nisr_crop_stats cur
              JOIN seasons s    ON s.season_id = cur.season_id
              JOIN seasons ps   ON ps.season_code = s.season_code AND ps.survey_year = s.survey_year - 1
              JOIN nisr_crop_stats prv ON prv.season_id = ps.season_id
                                      AND prv.district_id = cur.district_id
                                      AND prv.crop_id = cur.crop_id
              JOIN districts d  ON d.district_id = cur.district_id
              JOIN crops c      ON c.crop_id = cur.crop_id
             WHERE cur.run_id = :NEW.run_id
               AND prv.yield_kg_ha > 0
               AND cur.yield_kg_ha > 0
               AND cur.harvested_area_ha >= 500) x        -- only crops that matter in the district
     WHERE x.drop_pct > 30
       AND NOT EXISTS (SELECT 1 FROM alerts a
                        WHERE a.alert_type = 'YIELD_DROP'
                          AND a.district_id = x.district_id AND a.crop_id = x.crop_id AND a.season_id = x.season_id);
END;
/

-- A7 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_users_last_admin
FOR UPDATE OF account_status, role_code OR DELETE ON system_users
COMPOUND TRIGGER
    AFTER STATEMENT IS
        v_admins NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_admins FROM system_users
         WHERE role_code = 'ADMIN' AND account_status = 'ACTIVE';
        IF v_admins = 0 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Blocked by trigger: the system must keep at least one ACTIVE administrator.');
        END IF;
    END AFTER STATEMENT;
END trg_users_last_admin;
/

-- A8 -------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_alerts_review_stamp
BEFORE UPDATE OF alert_status ON alerts
FOR EACH ROW
BEGIN
    IF :OLD.alert_status = 'CLOSED' AND :NEW.alert_status <> 'CLOSED' THEN
        RAISE_APPLICATION_ERROR(-20019, 'Blocked by trigger: alert ' || :OLD.alert_id || ' is CLOSED and cannot be re-opened.');
    END IF;
    IF :NEW.alert_status IN ('REVIEWED','CLOSED') AND :OLD.alert_status <> :NEW.alert_status THEN
        :NEW.reviewed_at := SYSDATE;
        :NEW.reviewed_by := NVL(:NEW.reviewed_by, agri_security_pkg.current_user_id);
    END IF;
END;
/

-- =====================================================================
-- HISTORY: who did it, what changed, when
-- performed_by = the system user verified by agri_security_pkg;
-- db_user (default USER) = the Oracle account, so direct SQL changes are
-- also traced.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_audit_crop_production
AFTER INSERT OR UPDATE OR DELETE ON crop_production
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000); v_new VARCHAR2(1000);
BEGIN
    IF INSERTING THEN v_action := 'INSERT'; ELSIF UPDATING THEN v_action := 'UPDATE'; ELSE v_action := 'DELETE'; END IF;
    IF NOT INSERTING THEN
        v_old := 'qty=' || :OLD.harvest_qty_kg || ' status=' || :OLD.production_status ||
                 ' plot=' || :OLD.plot_id || ' crop=' || :OLD.crop_id;
    END IF;
    IF NOT DELETING THEN
        v_new := 'qty=' || :NEW.harvest_qty_kg || ' status=' || :NEW.production_status ||
                 ' plot=' || :NEW.plot_id || ' crop=' || :NEW.crop_id || ' yield=' || :NEW.yield_kg_ha;
    END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('CROP_PRODUCTION', NVL(:NEW.production_id, :OLD.production_id), v_action, v_old, v_new,
            agri_security_pkg.current_user_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_post_harvest
AFTER INSERT OR UPDATE OR DELETE ON post_harvest_events
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000); v_new VARCHAR2(1000);
BEGIN
    IF INSERTING THEN v_action := 'INSERT'; ELSIF UPDATING THEN v_action := 'UPDATE'; ELSE v_action := 'DELETE'; END IF;
    IF NOT INSERTING THEN v_old := :OLD.event_type || ' ' || :OLD.quantity_kg || 'kg prod=' || :OLD.production_id; END IF;
    IF NOT DELETING  THEN v_new := :NEW.event_type || ' ' || :NEW.quantity_kg || 'kg prod=' || :NEW.production_id; END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('POST_HARVEST_EVENTS', NVL(:NEW.event_id, :OLD.event_id), v_action, v_old, v_new,
            agri_security_pkg.current_user_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_system_users
AFTER INSERT OR UPDATE OR DELETE ON system_users
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000); v_new VARCHAR2(1000);
BEGIN
    IF INSERTING THEN v_action := 'INSERT'; ELSIF UPDATING THEN v_action := 'UPDATE'; ELSE v_action := 'DELETE'; END IF;
    IF NOT INSERTING THEN v_old := :OLD.username || ' role=' || :OLD.role_code || ' status=' || :OLD.account_status; END IF;
    IF NOT DELETING  THEN v_new := :NEW.username || ' role=' || :NEW.role_code || ' status=' || :NEW.account_status; END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('SYSTEM_USERS', NVL(:NEW.user_id, :OLD.user_id), v_action, v_old, v_new,
            agri_security_pkg.current_user_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_alerts
AFTER INSERT OR UPDATE ON alerts
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000);
BEGIN
    IF INSERTING THEN
        v_action := 'AUTO_ALERT';
    ELSE
        v_action := 'UPDATE';
        v_old := 'status=' || :OLD.alert_status || ' value=' || :OLD.metric_value;
    END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('ALERTS', :NEW.alert_id, v_action, v_old,
            :NEW.alert_type || ' status=' || :NEW.alert_status || ' value=' || :NEW.metric_value ||
                CASE WHEN :NEW.review_note IS NOT NULL THEN ' note=' || SUBSTR(:NEW.review_note, 1, 200) END,
            agri_security_pkg.current_user_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_farmers
AFTER INSERT OR DELETE OR UPDATE OF full_name, national_id, district_id, phone ON farmers
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000); v_new VARCHAR2(1000);
BEGIN
    IF INSERTING THEN v_action := 'INSERT'; ELSIF UPDATING THEN v_action := 'UPDATE'; ELSE v_action := 'DELETE'; END IF;
    IF NOT INSERTING THEN v_old := :OLD.full_name || ' nid=' || :OLD.national_id || ' district=' || :OLD.district_id; END IF;
    IF NOT DELETING  THEN v_new := :NEW.full_name || ' nid=' || :NEW.national_id || ' district=' || :NEW.district_id; END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('FARMERS', NVL(:NEW.farmer_id, :OLD.farmer_id), v_action, v_old, v_new,
            agri_security_pkg.current_user_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_plots
AFTER INSERT OR UPDATE OR DELETE ON plots
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10); v_old VARCHAR2(1000); v_new VARCHAR2(1000);
BEGIN
    IF INSERTING THEN v_action := 'INSERT'; ELSIF UPDATING THEN v_action := 'UPDATE'; ELSE v_action := 'DELETE'; END IF;
    IF NOT INSERTING THEN v_old := :OLD.plot_code || ' area=' || :OLD.area_ha || ' farmer=' || :OLD.farmer_id; END IF;
    IF NOT DELETING  THEN v_new := :NEW.plot_code || ' area=' || :NEW.area_ha || ' farmer=' || :NEW.farmer_id; END IF;
    INSERT INTO audit_log (table_name, record_id, action_type, old_values, new_values, performed_by)
    VALUES ('PLOTS', NVL(:NEW.plot_id, :OLD.plot_id), v_action, v_old, v_new,
            agri_security_pkg.current_user_id);
END;
/

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;
PROMPT === 06_triggers.sql completed ===
