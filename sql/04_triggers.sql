SET DEFINE OFF;
-- ============================================================================
-- INSY 8311 Final Project: Refugee Displacement Tracker
-- File: 04_triggers.sql
-- Purpose: 6 triggers (4 automatic business actions + 2 audit history triggers)
--   Action 1: trg_disp_derive_total   -> auto-calculates total_displaced & timestamp
--   Action 2: trg_disp_block_invalid  -> blocks negative counts, bad years, null keys
--   Action 3: trg_disp_surge_alert    -> compound trigger raising YoY & forecast alerts
--   Action 4: trg_disp_update_summary -> compound trigger maintaining COUNTRY_ANNUAL_SUMMARY
--   Audit  5: trg_audit_displacement  -> logs INSERT/UPDATE/DELETE on DISPLACEMENT_RECORDS
--   Audit  6: trg_audit_users         -> logs INSERT/UPDATE on APP_USERS
-- ============================================================================

-- 1. AUTOMATIC ACTION 1: Derive total_displaced & update timestamp
CREATE OR REPLACE TRIGGER trg_disp_derive_total
BEFORE INSERT OR UPDATE ON displacement_records
FOR EACH ROW
BEGIN
    :NEW.refugees          := NVL(:NEW.refugees, 0);
    :NEW.asylum_seekers    := NVL(:NEW.asylum_seekers, 0);
    :NEW.other_intl_prot   := NVL(:NEW.other_intl_prot, 0);
    :NEW.idps              := NVL(:NEW.idps, 0);
    :NEW.stateless_persons := NVL(:NEW.stateless_persons, 0);
    :NEW.others_of_concern := NVL(:NEW.others_of_concern, 0);
    :NEW.host_community    := NVL(:NEW.host_community, 0);

    :NEW.total_displaced := :NEW.refugees
                          + :NEW.asylum_seekers
                          + :NEW.other_intl_prot
                          + :NEW.idps
                          + :NEW.stateless_persons
                          + :NEW.others_of_concern
                          + :NEW.host_community;

    IF INSERTING THEN
        :NEW.created_at := NVL(:NEW.created_at, SYSTIMESTAMP);
        :NEW.status     := NVL(:NEW.status, 'APPROVED');
    ELSE
        :NEW.updated_at := SYSTIMESTAMP;
    END IF;
END;
/

-- 2. AUTOMATIC ACTION 2: Block invalid records even on direct SQL writes
CREATE OR REPLACE TRIGGER trg_disp_block_invalid
BEFORE INSERT OR UPDATE ON displacement_records
FOR EACH ROW
BEGIN
    IF :NEW.stat_year IS NULL OR :NEW.origin_code IS NULL OR :NEW.asylum_code IS NULL THEN
        RAISE_APPLICATION_ERROR(-20006, 'Year, origin country, and asylum country are required (Rule R2).');
    END IF;

    IF :NEW.stat_year < pkg_rules.c_min_year OR :NEW.stat_year > pkg_rules.c_max_year THEN
        RAISE_APPLICATION_ERROR(
            -20007,
            'Year ' || :NEW.stat_year || ' is outside valid range '
            || pkg_rules.c_min_year || '-' || pkg_rules.c_max_year || ' (Rule R2).'
        );
    END IF;

    IF :NEW.refugees < pkg_rules.c_min_count
       OR :NEW.asylum_seekers < pkg_rules.c_min_count
       OR :NEW.other_intl_prot < pkg_rules.c_min_count
       OR :NEW.idps < pkg_rules.c_min_count
       OR :NEW.stateless_persons < pkg_rules.c_min_count
       OR :NEW.others_of_concern < pkg_rules.c_min_count
       OR :NEW.host_community < pkg_rules.c_min_count
    THEN
        RAISE_APPLICATION_ERROR(-20005, 'Population counts cannot be negative (Rule R1).');
    END IF;
END;
/

-- 3. AUTOMATIC ACTION 3: Early-Warning Surge & Prediction-Breach Alert Trigger
--    Uses a Compound Trigger to avoid ORA-04091 mutating table errors during bulk loads.
CREATE OR REPLACE TRIGGER trg_disp_surge_alert
FOR INSERT OR UPDATE ON displacement_records
COMPOUND TRIGGER

    TYPE t_rec_info IS RECORD (
        record_id   displacement_records.record_id%TYPE,
        stat_year   displacement_records.stat_year%TYPE,
        origin_code displacement_records.origin_code%TYPE,
        asylum_code displacement_records.asylum_code%TYPE,
        refugees    displacement_records.refugees%TYPE
    );
    TYPE t_rec_tab IS TABLE OF t_rec_info INDEX BY PLS_INTEGER;
    g_rows t_rec_tab;

    AFTER EACH ROW IS
        v_idx PLS_INTEGER := g_rows.COUNT + 1;
    BEGIN
        IF :NEW.status <> 'REJECTED' THEN
            g_rows(v_idx).record_id   := :NEW.record_id;
            g_rows(v_idx).stat_year   := :NEW.stat_year;
            g_rows(v_idx).origin_code := :NEW.origin_code;
            g_rows(v_idx).asylum_code := :NEW.asylum_code;
            g_rows(v_idx).refugees    := :NEW.refugees;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_prev_ref   NUMBER;
        v_pred_ref   NUMBER;
        v_abs_chg    NUMBER;
        v_pct_chg    NUMBER;
        v_sev        VARCHAR2(15);
    BEGIN
        FOR i IN 1 .. g_rows.COUNT LOOP
            -- A) Check Year-over-Year surge against previous year (Rule R5)
            v_prev_ref := NULL;
            BEGIN
                SELECT refugees
                  INTO v_prev_ref
                  FROM displacement_records
                 WHERE stat_year   = g_rows(i).stat_year - 1
                   AND origin_code = g_rows(i).origin_code
                   AND asylum_code = g_rows(i).asylum_code
                   AND ROWNUM      = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_prev_ref := NULL;
            END;

            IF v_prev_ref IS NOT NULL AND v_prev_ref > 0 THEN
                v_abs_chg := g_rows(i).refugees - v_prev_ref;
                v_pct_chg := ROUND((v_abs_chg / v_prev_ref) * 100, 2);

                IF v_pct_chg > pkg_rules.c_alert_pct_threshold
                   AND v_abs_chg >= pkg_rules.c_alert_abs_threshold
                THEN
                    v_sev := CASE
                                 WHEN v_pct_chg >= 100 OR v_abs_chg >= 50000 THEN 'CRITICAL'
                                 WHEN v_pct_chg >= 50  OR v_abs_chg >= 10000 THEN 'HIGH'
                                 ELSE 'MEDIUM'
                             END;

                    INSERT INTO displacement_alerts (
                        record_id, stat_year, origin_code, asylum_code, alert_type,
                        baseline_val, actual_val, abs_change, pct_change, severity, alert_message
                    ) VALUES (
                        g_rows(i).record_id, g_rows(i).stat_year, g_rows(i).origin_code, g_rows(i).asylum_code,
                        'YOY_SURGE', v_prev_ref, g_rows(i).refugees, v_abs_chg, v_pct_chg, v_sev,
                        'YoY refugee surge +' || TO_CHAR(v_abs_chg, 'FM999,999,999')
                        || ' (+' || TO_CHAR(v_pct_chg, 'FM999,990.0') || '%) on corridor '
                        || g_rows(i).origin_code || ' -> ' || g_rows(i).asylum_code
                    );
                END IF;
            END IF;

            -- B) Check against stored 2026 forecast (Rule R6: prediction used in live system!)
            v_pred_ref := NULL;
            BEGIN
                SELECT predicted_refugees
                  INTO v_pred_ref
                  FROM displacement_predictions
                 WHERE forecast_year = g_rows(i).stat_year
                   AND origin_code   = g_rows(i).origin_code
                   AND asylum_code   = g_rows(i).asylum_code
                   AND ROWNUM        = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_pred_ref := NULL;
            END;

            IF v_pred_ref IS NOT NULL AND v_pred_ref > 0 THEN
                v_abs_chg := g_rows(i).refugees - v_pred_ref;
                v_pct_chg := ROUND((v_abs_chg / v_pred_ref) * 100, 2);

                IF v_pct_chg > pkg_rules.c_pred_breach_pct THEN
                    v_sev := CASE WHEN v_pct_chg >= 50 THEN 'CRITICAL' ELSE 'HIGH' END;

                    INSERT INTO displacement_alerts (
                        record_id, stat_year, origin_code, asylum_code, alert_type,
                        baseline_val, actual_val, abs_change, pct_change, severity, alert_message
                    ) VALUES (
                        g_rows(i).record_id, g_rows(i).stat_year, g_rows(i).origin_code, g_rows(i).asylum_code,
                        'PREDICTION_BREACH', v_pred_ref, g_rows(i).refugees, v_abs_chg, v_pct_chg, v_sev,
                        'Count ' || TO_CHAR(g_rows(i).refugees, 'FM999,999,999')
                        || ' is ' || TO_CHAR(v_pct_chg, 'FM999,990.0') || '% above forecast ('
                        || TO_CHAR(v_pred_ref, 'FM999,999,999') || ') for '
                        || g_rows(i).origin_code || ' -> ' || g_rows(i).asylum_code
                    );
                END IF;
            END IF;
        END LOOP;
        g_rows.DELETE;
    END AFTER STATEMENT;
END trg_disp_surge_alert;
/

-- 4. AUTOMATIC ACTION 4: Maintain COUNTRY_ANNUAL_SUMMARY automatically
CREATE OR REPLACE TRIGGER trg_disp_update_summary
FOR INSERT OR UPDATE OR DELETE ON displacement_records
COMPOUND TRIGGER

    TYPE t_key_set IS TABLE OF VARCHAR2(10) INDEX BY VARCHAR2(20);
    g_keys t_key_set;

    AFTER EACH ROW IS
        v_key VARCHAR2(20);
    BEGIN
        IF INSERTING OR UPDATING THEN
            v_key := TO_CHAR(:NEW.stat_year) || ':' || :NEW.asylum_code;
            g_keys(v_key) := 'Y';
        END IF;
        IF DELETING OR UPDATING THEN
            v_key := TO_CHAR(:OLD.stat_year) || ':' || :OLD.asylum_code;
            g_keys(v_key) := 'Y';
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key    VARCHAR2(20);
        v_year   NUMBER(4);
        v_asylum VARCHAR2(3);
    BEGIN
        v_key := g_keys.FIRST;
        WHILE v_key IS NOT NULL LOOP
            v_year   := TO_NUMBER(SUBSTR(v_key, 1, 4));
            v_asylum := SUBSTR(v_key, 6, 3);

            MERGE INTO country_annual_summary cas
            USING (
                SELECT v_year   AS stat_year,
                       v_asylum AS asylum_code,
                       NVL(SUM(refugees), 0)        AS tot_ref,
                       NVL(SUM(asylum_seekers), 0)  AS tot_asyl,
                       NVL(SUM(total_displaced), 0) AS tot_disp,
                       COUNT(DISTINCT origin_code)  AS orig_cnt
                  FROM displacement_records
                 WHERE stat_year   = v_year
                   AND asylum_code = v_asylum
                   AND status     <> 'REJECTED'
            ) src
            ON (cas.stat_year = src.stat_year AND cas.asylum_code = src.asylum_code)
            WHEN MATCHED THEN
                UPDATE SET cas.total_refugees       = src.tot_ref,
                           cas.total_asylum_seekers = src.tot_asyl,
                           cas.total_displaced      = src.tot_disp,
                           cas.origin_count         = src.orig_cnt,
                           cas.last_updated         = SYSTIMESTAMP
            WHEN NOT MATCHED THEN
                INSERT (stat_year, asylum_code, total_refugees, total_asylum_seekers, total_displaced, origin_count)
                VALUES (src.stat_year, src.asylum_code, src.tot_ref, src.tot_asyl, src.tot_disp, src.orig_cnt);

            v_key := g_keys.NEXT(v_key);
        END LOOP;
        g_keys.DELETE;
    END AFTER STATEMENT;
END trg_disp_update_summary;
/

-- 5. AUDIT HISTORY TRIGGER 1: Track INSERT/UPDATE/DELETE on DISPLACEMENT_RECORDS
CREATE OR REPLACE TRIGGER trg_audit_displacement
AFTER INSERT OR UPDATE OR DELETE ON displacement_records
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        -- Skip logging every single row during massive initial ETL load if submitted_by IS NULL
        IF :NEW.submitted_by IS NOT NULL THEN
            INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
            VALUES (
                pkg_security.get_app_user, 'INSERT', 'DISPLACEMENT_RECORDS', :NEW.record_id,
                NULL,
                'refugees=' || :NEW.refugees || ', status=' || :NEW.status,
                :NEW.stat_year || ' ' || :NEW.origin_code || ' -> ' || :NEW.asylum_code
            );
        END IF;
    ELSIF UPDATING THEN
        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user,
            CASE WHEN :OLD.status <> :NEW.status AND :NEW.status = 'APPROVED' THEN 'APPROVE' ELSE 'UPDATE' END,
            'DISPLACEMENT_RECORDS', :NEW.record_id,
            'refugees=' || :OLD.refugees || ', status=' || :OLD.status,
            'refugees=' || :NEW.refugees || ', status=' || :NEW.status,
            :NEW.stat_year || ' ' || :NEW.origin_code || ' -> ' || :NEW.asylum_code
        );
    ELSIF DELETING THEN
        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user, 'DELETE', 'DISPLACEMENT_RECORDS', :OLD.record_id,
            'refugees=' || :OLD.refugees || ', status=' || :OLD.status,
            NULL,
            :OLD.stat_year || ' ' || :OLD.origin_code || ' -> ' || :OLD.asylum_code
        );
    END IF;
END;
/

-- 6. AUDIT HISTORY TRIGGER 2: Track user creation and ACTIVE/INACTIVE changes
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE ON app_users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user, 'INSERT', 'APP_USERS', :NEW.user_id,
            NULL, :NEW.username || ' (' || :NEW.status || ')',
            'Created user ' || :NEW.full_name
        );
    ELSIF UPDATING AND :OLD.status <> :NEW.status THEN
        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user, 'STATUS_CHANGE', 'APP_USERS', :NEW.user_id,
            :OLD.status, :NEW.status,
            'User ' || :NEW.username || ' status changed'
        );
    END IF;
END;
/

PROMPT 04_triggers.sql completed: 4 automatic business triggers + 2 audit triggers created.
