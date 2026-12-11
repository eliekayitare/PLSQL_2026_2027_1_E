SET DEFINE OFF;
-- ============================================================================
-- INSY 8311 Final Project: Refugee Displacement Tracker
-- File: 05_packages_load_ops_analytics.sql
-- Purpose:
--   1. pkg_load      : ETL loader using cursor + BULK COLLECT LIMIT 1000 + FORALL
--   2. pkg_officer   : Field officer & approver operations enforcing business rules
--   3. pkg_admin     : User management & audit history inspection
--   4. pkg_analytics : Functions & cursor-based reports for SQL Developer & UI
-- ============================================================================

-- ============================================================================
-- PACKAGE 3: pkg_load (Staging -> Clean tables + Reject log + Load Report)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_load AS
    FUNCTION clean_country_name(p_raw_name IN VARCHAR2) RETURN VARCHAR2;
    PROCEDURE run_load(p_user_id IN NUMBER);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

    FUNCTION clean_country_name(p_raw_name IN VARCHAR2) RETURN VARCHAR2 IS
        v_name VARCHAR2(150) := TRIM(p_raw_name);
    BEGIN
        -- Standardize real UTF-8 mojibake found in the UNHCR export
        v_name := REPLACE(v_name, 'TÃ¼rkiye', 'Türkiye');
        v_name := REPLACE(v_name, 'CÃ´te d''Ivoire', 'Côte d''Ivoire');
        v_name := REPLACE(v_name, 'CuraÃ§ao', 'Curaçao');
        RETURN v_name;
    END clean_country_name;

    PROCEDURE run_load(p_user_id IN NUMBER) IS
        CURSOR c_stg IS
            SELECT stg_id, raw_year, raw_origin_code, raw_asylum_code,
                   raw_origin_name, raw_asylum_name,
                   raw_refugees, raw_asylum_seek, raw_other_prot,
                   raw_idps, raw_stateless, raw_others_conc, raw_host_comm
              FROM stg_displacement_raw
             ORDER BY TO_NUMBER(CASE WHEN REGEXP_LIKE(TRIM(raw_year), '^\d+$') THEN TRIM(raw_year) ELSE '9999' END),
                      stg_id;

        TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
        v_batch t_stg_tab;

        TYPE t_clean_rec IS RECORD (
            stat_year         NUMBER(4),
            origin_code       VARCHAR2(3),
            asylum_code       VARCHAR2(3),
            refugees          NUMBER(12),
            asylum_seekers    NUMBER(12),
            other_intl_prot   NUMBER(12),
            idps              NUMBER(12),
            stateless_persons NUMBER(12),
            others_of_concern NUMBER(12),
            host_community    NUMBER(12)
        );
        TYPE t_clean_tab IS TABLE OF t_clean_rec INDEX BY PLS_INTEGER;
        v_clean t_clean_tab;

        TYPE t_rej_rec IS RECORD (
            raw_year        VARCHAR2(20),
            raw_origin_code VARCHAR2(20),
            raw_asylum_code VARCHAR2(20),
            raw_origin_name VARCHAR2(150),
            raw_asylum_name VARCHAR2(150),
            raw_refugees    VARCHAR2(30),
            reject_reason   VARCHAR2(50)
        );
        TYPE t_rej_tab IS TABLE OF t_rej_rec INDEX BY PLS_INTEGER;
        v_rej t_rej_tab;

        TYPE t_seen_map IS TABLE OF VARCHAR2(1) INDEX BY VARCHAR2(20);
        v_seen t_seen_map;

        v_run_id      NUMBER;
        v_start_ts    TIMESTAMP := SYSTIMESTAMP;
        v_end_ts      TIMESTAMP;
        v_duration    NUMBER(10,2);
        v_rows_read   NUMBER := 0;
        v_rows_loaded NUMBER := 0;
        v_rows_rej    NUMBER := 0;

        v_yr          NUMBER;
        v_oc          VARCHAR2(20);
        v_ac          VARCHAR2(20);
        v_ref         NUMBER;
        v_asyl        NUMBER;
        v_oip         NUMBER;
        v_idp         NUMBER;
        v_stat        NUMBER;
        v_oth         NUMBER;
        v_host        NUMBER;
        v_tot         NUMBER;
        v_key         VARCHAR2(20);
        v_reason      VARCHAR2(50);
        v_cidx        PLS_INTEGER;
        v_ridx        PLS_INTEGER;
        v_exists_cnt  NUMBER;
    BEGIN
        -- Enforce RBAC in PL/SQL (Admin only)
        pkg_security.check_access(p_user_id, 'RUN_LOAD');

        INSERT INTO load_runs (started_at, run_by)
        VALUES (v_start_ts, pkg_security.get_app_user)
        RETURNING load_run_id INTO v_run_id;

        DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' started ' || TO_CHAR(v_start_ts, 'DD-MON-YYYY HH24:MI:SS'));

        -- Pre-load existing keys so re-runs safely flag duplicates instead of crashing
        FOR r_ex IN (SELECT stat_year || ':' || origin_code || ':' || asylum_code AS k FROM displacement_records) LOOP
            v_seen(r_ex.k) := 'Y';
        END LOOP;

        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_batch LIMIT 1000;
            EXIT WHEN v_batch.COUNT = 0;

            v_clean.DELETE;
            v_rej.DELETE;

            FOR i IN 1 .. v_batch.COUNT LOOP
                v_rows_read := v_rows_read + 1;
                v_reason    := NULL;
                v_oc        := UPPER(TRIM(v_batch(i).raw_origin_code));
                v_ac        := UPPER(TRIM(v_batch(i).raw_asylum_code));

                -- Parse numeric values safely
                BEGIN
                    v_yr   := TO_NUMBER(TRIM(v_batch(i).raw_year));
                    v_ref  := TO_NUMBER(NVL(TRIM(v_batch(i).raw_refugees), '0'));
                    v_asyl := TO_NUMBER(NVL(TRIM(v_batch(i).raw_asylum_seek), '0'));
                    v_oip  := TO_NUMBER(NVL(TRIM(v_batch(i).raw_other_prot), '0'));
                    v_idp  := TO_NUMBER(NVL(TRIM(v_batch(i).raw_idps), '0'));
                    v_stat := TO_NUMBER(NVL(TRIM(v_batch(i).raw_stateless), '0'));
                    v_oth  := TO_NUMBER(NVL(TRIM(v_batch(i).raw_others_conc), '0'));
                    v_host := TO_NUMBER(NVL(TRIM(v_batch(i).raw_host_comm), '0'));
                EXCEPTION
                    WHEN VALUE_ERROR THEN
                        v_reason := 'BAD_NUMBER_FORMAT';
                END;

                IF v_reason IS NULL THEN
                    v_tot := v_ref + v_asyl + v_oip + v_idp + v_stat + v_oth + v_host;
                    v_key := TO_CHAR(v_yr) || ':' || v_oc || ':' || v_ac;

                    IF v_yr IS NULL OR v_yr < pkg_rules.c_min_year OR v_yr > pkg_rules.c_max_year THEN
                        v_reason := 'INVALID_YEAR';
                    ELSIF v_ref < 0 OR v_asyl < 0 OR v_oip < 0 OR v_idp < 0 OR v_stat < 0 OR v_oth < 0 OR v_host < 0 THEN
                        v_reason := 'NEGATIVE_COUNT';
                    ELSIF v_oc IS NULL OR v_oc = 'UKN' OR NOT REGEXP_LIKE(v_oc, '^[A-Z]{3}$') THEN
                        v_reason := 'UNKNOWN_ORIGIN';
                    ELSIF v_ac IS NULL OR v_ac = 'UKN' OR NOT REGEXP_LIKE(v_ac, '^[A-Z]{3}$') THEN
                        v_reason := 'UNKNOWN_ASYLUM';
                    ELSIF v_tot = 0 THEN
                        v_reason := 'ZERO_TOTAL_RECORD';
                    ELSIF v_oc = v_ac AND v_ref = 0 AND v_asyl = 0 THEN
                        v_reason := 'SELF_COUNTRY_IDP_ONLY';
                    ELSIF v_seen.EXISTS(v_key) THEN
                        v_reason := 'DUPLICATE_ROW';
                    END IF;
                END IF;

                IF v_reason IS NOT NULL THEN
                    v_ridx := v_rej.COUNT + 1;
                    v_rej(v_ridx).raw_year        := v_batch(i).raw_year;
                    v_rej(v_ridx).raw_origin_code := v_batch(i).raw_origin_code;
                    v_rej(v_ridx).raw_asylum_code := v_batch(i).raw_asylum_code;
                    v_rej(v_ridx).raw_origin_name := v_batch(i).raw_origin_name;
                    v_rej(v_ridx).raw_asylum_name := v_batch(i).raw_asylum_name;
                    v_rej(v_ridx).raw_refugees    := v_batch(i).raw_refugees;
                    v_rej(v_ridx).reject_reason   := v_reason;
                    v_rows_rej := v_rows_rej + 1;
                ELSE
                    -- Ensure countries exist in master table with cleaned UTF-8 names
                    SELECT COUNT(*) INTO v_exists_cnt FROM countries WHERE country_code = v_oc;
                    IF v_exists_cnt = 0 THEN
                        INSERT INTO countries (country_code, country_name, region_id, is_priority_host)
                        VALUES (v_oc, clean_country_name(v_batch(i).raw_origin_name), 6, 'N');
                    END IF;

                    SELECT COUNT(*) INTO v_exists_cnt FROM countries WHERE country_code = v_ac;
                    IF v_exists_cnt = 0 THEN
                        INSERT INTO countries (country_code, country_name, region_id, is_priority_host)
                        VALUES (v_ac, clean_country_name(v_batch(i).raw_asylum_name), 6, 'N');
                    END IF;

                    v_seen(v_key) := 'Y';
                    v_cidx := v_clean.COUNT + 1;
                    v_clean(v_cidx).stat_year         := v_yr;
                    v_clean(v_cidx).origin_code       := v_oc;
                    v_clean(v_cidx).asylum_code       := v_ac;
                    v_clean(v_cidx).refugees          := v_ref;
                    v_clean(v_cidx).asylum_seekers    := v_asyl;
                    v_clean(v_cidx).other_intl_prot   := v_oip;
                    v_clean(v_cidx).idps              := v_idp;
                    v_clean(v_cidx).stateless_persons := v_stat;
                    v_clean(v_cidx).others_of_concern := v_oth;
                    v_clean(v_cidx).host_community    := v_host;
                    v_rows_loaded := v_rows_loaded + 1;
                END IF;
            END LOOP;

            -- Bulk insert clean records using FORALL
            IF v_clean.COUNT > 0 THEN
                FORALL j IN 1 .. v_clean.COUNT
                    INSERT INTO displacement_records (
                        stat_year, origin_code, asylum_code,
                        refugees, asylum_seekers, other_intl_prot,
                        idps, stateless_persons, others_of_concern, host_community,
                        status, submitted_by, approved_by
                    ) VALUES (
                        v_clean(j).stat_year, v_clean(j).origin_code, v_clean(j).asylum_code,
                        v_clean(j).refugees, v_clean(j).asylum_seekers, v_clean(j).other_intl_prot,
                        v_clean(j).idps, v_clean(j).stateless_persons, v_clean(j).others_of_concern,
                        v_clean(j).host_community,
                        'APPROVED', NULL, p_user_id
                    );
            END IF;

            -- Bulk insert rejected rows using FORALL (bad rows are NEVER deleted)
            IF v_rej.COUNT > 0 THEN
                FORALL j IN 1 .. v_rej.COUNT
                    INSERT INTO load_rejects (
                        load_run_id, raw_year, raw_origin_code, raw_asylum_code,
                        raw_origin_name, raw_asylum_name, raw_refugees, reject_reason
                    ) VALUES (
                        v_run_id, v_rej(j).raw_year, v_rej(j).raw_origin_code, v_rej(j).raw_asylum_code,
                        v_rej(j).raw_origin_name, v_rej(j).raw_asylum_name, v_rej(j).raw_refugees, v_rej(j).reject_reason
                    );
            END IF;
        END LOOP;
        CLOSE c_stg;

        v_end_ts   := SYSTIMESTAMP;
        v_duration := ROUND(
            EXTRACT(SECOND FROM (v_end_ts - v_start_ts))
            + EXTRACT(MINUTE FROM (v_end_ts - v_start_ts)) * 60, 2
        );

        UPDATE load_runs
           SET finished_at   = v_end_ts,
               rows_read     = v_rows_read,
               rows_loaded   = v_rows_loaded,
               rows_rejected = v_rows_rej,
               duration_sec  = v_duration
         WHERE load_run_id = v_run_id;

        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user, 'LOAD', 'DISPLACEMENT_RECORDS', v_run_id,
            'read=' || v_rows_read, 'loaded=' || v_rows_loaded || ', rejected=' || v_rows_rej,
            'ETL batch completed in ' || v_duration || 's (BULK COLLECT LIMIT 1000, FORALL)'
        );

        COMMIT;

        -- Print formatted load report matching Demo Step 5
        DBMS_OUTPUT.PUT_LINE('Rows read from staging ........... ' || TO_CHAR(v_rows_read,   'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Rows loaded into DISPLACEMENT .... ' || TO_CHAR(v_rows_loaded, 'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Rows rejected .................... ' || TO_CHAR(v_rows_rej,    'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
        FOR r IN (
            SELECT reject_reason, COUNT(*) AS cnt
              FROM load_rejects
             WHERE load_run_id = v_run_id
             GROUP BY reject_reason
             ORDER BY cnt DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reject_reason, 26, '.') || ' ' || TO_CHAR(r.cnt, 'FM999,999'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Load finished in ' || v_duration || ' s (BULK COLLECT LIMIT 1000, FORALL)');
    END run_load;

END pkg_load;
/

-- ============================================================================
-- PACKAGE 4: pkg_officer (Operational procedures enforcing all business rules)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_officer AS
    PROCEDURE submit_record(
        p_user_id         IN  NUMBER,
        p_stat_year       IN  NUMBER,
        p_origin_code     IN  VARCHAR2,
        p_asylum_code     IN  VARCHAR2,
        p_refugees        IN  NUMBER,
        p_asylum_seekers  IN  NUMBER DEFAULT 0,
        p_other_intl_prot IN  NUMBER DEFAULT 0,
        p_idps            IN  NUMBER DEFAULT 0,
        p_stateless       IN  NUMBER DEFAULT 0,
        p_others          IN  NUMBER DEFAULT 0,
        p_host_community  IN  NUMBER DEFAULT 0,
        p_record_id       OUT NUMBER
    );

    PROCEDURE approve_record(
        p_user_id   IN NUMBER,
        p_record_id IN NUMBER
    );

    PROCEDURE resolve_alert(
        p_user_id  IN NUMBER,
        p_alert_id IN NUMBER,
        p_note     IN VARCHAR2 DEFAULT 'Reviewed and actioned'
    );
END pkg_officer;
/

CREATE OR REPLACE PACKAGE BODY pkg_officer AS

    PROCEDURE submit_record(
        p_user_id         IN  NUMBER,
        p_stat_year       IN  NUMBER,
        p_origin_code     IN  VARCHAR2,
        p_asylum_code     IN  VARCHAR2,
        p_refugees        IN  NUMBER,
        p_asylum_seekers  IN  NUMBER DEFAULT 0,
        p_other_intl_prot IN  NUMBER DEFAULT 0,
        p_idps            IN  NUMBER DEFAULT 0,
        p_stateless       IN  NUMBER DEFAULT 0,
        p_others          IN  NUMBER DEFAULT 0,
        p_host_community  IN  NUMBER DEFAULT 0,
        p_record_id       OUT NUMBER
    ) IS
        v_role      roles.role_name%TYPE;
        v_prev_ref  NUMBER := NULL;
        v_pct_jump  NUMBER;
        v_status    VARCHAR2(20);
        v_oc        VARCHAR2(3) := UPPER(TRIM(p_origin_code));
        v_ac        VARCHAR2(3) := UPPER(TRIM(p_asylum_code));
    BEGIN
        -- 1. Enforce active status, role permission, and assigned-country scope (Rules R3 & R4)
        pkg_security.check_access(p_user_id, 'SUBMIT_RECORD', v_ac);
        v_role := pkg_security.get_user_role(p_user_id);

        -- 2. Rule R2: Required fields & valid year
        IF p_stat_year IS NULL OR v_oc IS NULL OR v_ac IS NULL THEN
            RAISE_APPLICATION_ERROR(-20006, 'Year, origin country, and asylum country are required (Rule R2).');
        END IF;

        IF p_stat_year < pkg_rules.c_min_year OR p_stat_year > pkg_rules.c_max_year THEN
            RAISE_APPLICATION_ERROR(
                -20007,
                'Year ' || p_stat_year || ' must be between '
                || pkg_rules.c_min_year || ' and ' || pkg_rules.c_max_year || ' (Rule R2).'
            );
        END IF;

        -- 3. Rule R1: Non-negative population counts
        IF NVL(p_refugees, 0) < pkg_rules.c_min_count
           OR NVL(p_asylum_seekers, 0) < pkg_rules.c_min_count
           OR NVL(p_other_intl_prot, 0) < pkg_rules.c_min_count
           OR NVL(p_idps, 0) < pkg_rules.c_min_count
           OR NVL(p_stateless, 0) < pkg_rules.c_min_count
           OR NVL(p_others, 0) < pkg_rules.c_min_count
           OR NVL(p_host_community, 0) < pkg_rules.c_min_count
        THEN
            RAISE_APPLICATION_ERROR(-20005, 'Population counts cannot be negative (Rule R1).');
        END IF;

        -- 4. Rule R7: Variance guard — if refugees jump > c_approval_jump_pct (default 50%)
        --    above the prior approved year, a FIELD_OFFICER cannot directly save it;
        --    an ADMIN must approve/submit it. (Easy to test live in Step 6 & Step 14!)
        BEGIN
            SELECT refugees
              INTO v_prev_ref
              FROM displacement_records
             WHERE stat_year   = p_stat_year - 1
               AND origin_code = v_oc
               AND asylum_code = v_ac
               AND status      = 'APPROVED'
               AND ROWNUM      = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_prev_ref := NULL;
        END;

        IF v_prev_ref IS NOT NULL AND v_prev_ref > 0 AND v_role = 'FIELD_OFFICER' THEN
            v_pct_jump := ROUND(((p_refugees - v_prev_ref) / v_prev_ref) * 100, 1);
            IF v_pct_jump > pkg_rules.c_approval_jump_pct THEN
                RAISE_APPLICATION_ERROR(
                    -20008,
                    'Refugee count ' || TO_CHAR(p_refugees, 'FM999,999,999')
                    || ' is ' || v_pct_jump || '% above the last approved count ('
                    || TO_CHAR(v_prev_ref, 'FM999,999,999') || '), exceeding the '
                    || pkg_rules.c_approval_jump_pct || '% limit. An Admin must submit or approve it (Rule R7).'
                );
            END IF;
        END IF;

        v_status := CASE WHEN v_role = 'ADMIN' THEN 'APPROVED' ELSE 'PENDING_REVIEW' END;

        INSERT INTO displacement_records (
            stat_year, origin_code, asylum_code,
            refugees, asylum_seekers, other_intl_prot,
            idps, stateless_persons, others_of_concern, host_community,
            status, submitted_by, approved_by
        ) VALUES (
            p_stat_year, v_oc, v_ac,
            p_refugees, p_asylum_seekers, p_other_intl_prot,
            p_idps, p_stateless, p_others, p_host_community,
            v_status, p_user_id, CASE WHEN v_role = 'ADMIN' THEN p_user_id ELSE NULL END
        ) RETURNING record_id INTO p_record_id;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Record saved (id ' || p_record_id || '). Status: ' || v_status || '.');
    END submit_record;

    PROCEDURE approve_record(
        p_user_id   IN NUMBER,
        p_record_id IN NUMBER
    ) IS
        v_cnt NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'APPROVE_RECORD');

        SELECT COUNT(*) INTO v_cnt FROM displacement_records WHERE record_id = p_record_id;
        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20009, 'Displacement record ID ' || p_record_id || ' not found.');
        END IF;

        UPDATE displacement_records
           SET status      = 'APPROVED',
               approved_by = p_user_id
         WHERE record_id   = p_record_id;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Record ' || p_record_id || ' approved by ' || pkg_security.get_app_user || '.');
    END approve_record;

    PROCEDURE resolve_alert(
        p_user_id  IN NUMBER,
        p_alert_id IN NUMBER,
        p_note     IN VARCHAR2 DEFAULT 'Reviewed and actioned'
    ) IS
        v_asylum displacement_alerts.asylum_code%TYPE;
        v_old_st displacement_alerts.alert_status%TYPE;
    BEGIN
        BEGIN
            SELECT asylum_code, alert_status
              INTO v_asylum, v_old_st
              FROM displacement_alerts
             WHERE alert_id = p_alert_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20009, 'Alert ID ' || p_alert_id || ' not found.');
        END;

        pkg_security.check_access(p_user_id, 'RESOLVE_ALERT', v_asylum);

        UPDATE displacement_alerts
           SET alert_status = 'RESOLVED',
               resolved_by  = p_user_id,
               resolved_at  = SYSTIMESTAMP
         WHERE alert_id     = p_alert_id;

        INSERT INTO audit_log (changed_by, action_type, table_name, record_id, old_value, new_value, details)
        VALUES (
            pkg_security.get_app_user, 'RESOLVE', 'DISPLACEMENT_ALERTS', p_alert_id,
            v_old_st, 'RESOLVED', SUBSTR(p_note, 1, 280)
        );

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' marked RESOLVED by ' || pkg_security.get_app_user || '.');
    END resolve_alert;

END pkg_officer;
/

-- ============================================================================
-- PACKAGE 5: pkg_admin (User lifecycle & audit log access)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_admin AS
    PROCEDURE create_user(
        p_admin_id        IN  NUMBER,
        p_username        IN  VARCHAR2,
        p_full_name       IN  VARCHAR2,
        p_role_name       IN  VARCHAR2,
        p_assigned_country IN VARCHAR2 DEFAULT NULL,
        p_new_user_id     OUT NUMBER
    );

    PROCEDURE set_user_status(
        p_admin_id       IN NUMBER,
        p_target_user_id IN NUMBER,
        p_new_status     IN VARCHAR2
    );

    PROCEDURE print_audit_log(
        p_admin_id IN NUMBER,
        p_limit    IN NUMBER DEFAULT 10
    );
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

    PROCEDURE create_user(
        p_admin_id        IN  NUMBER,
        p_username        IN  VARCHAR2,
        p_full_name       IN  VARCHAR2,
        p_role_name       IN  VARCHAR2,
        p_assigned_country IN VARCHAR2 DEFAULT NULL,
        p_new_user_id     OUT NUMBER
    ) IS
        v_role_id roles.role_id%TYPE;
    BEGIN
        pkg_security.check_access(p_admin_id, 'MANAGE_USERS');

        BEGIN
            SELECT role_id INTO v_role_id FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20010, 'Invalid role name: ' || p_role_name);
        END;

        INSERT INTO app_users (username, full_name, role_id, assigned_country_code, status)
        VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), v_role_id, UPPER(TRIM(p_assigned_country)), 'ACTIVE')
        RETURNING user_id INTO p_new_user_id;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('User "' || LOWER(TRIM(p_username)) || '" created with ID ' || p_new_user_id || '.');
    END create_user;

    PROCEDURE set_user_status(
        p_admin_id       IN NUMBER,
        p_target_user_id IN NUMBER,
        p_new_status     IN VARCHAR2
    ) IS
        v_st VARCHAR2(10) := UPPER(TRIM(p_new_status));
    BEGIN
        pkg_security.check_access(p_admin_id, 'MANAGE_USERS');

        IF v_st NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20010, 'Status must be ACTIVE or INACTIVE.');
        END IF;

        UPDATE app_users
           SET status = v_st
         WHERE user_id = p_target_user_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Target user ID ' || p_target_user_id || ' not found.');
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('User ID ' || p_target_user_id || ' status updated to ' || v_st || '.');
    END set_user_status;

    PROCEDURE print_audit_log(
        p_admin_id IN NUMBER,
        p_limit    IN NUMBER DEFAULT 10
    ) IS
        CURSOR c_log IS
            SELECT TO_CHAR(changed_at, 'DD-MON HH24:MI:SS') AS ts,
                   changed_by, action_type, table_name, record_id, new_value
              FROM audit_log
             ORDER BY audit_id DESC
             FETCH FIRST p_limit ROWS ONLY;
    BEGIN
        pkg_security.check_access(p_admin_id, 'MANAGE_USERS');
        DBMS_OUTPUT.PUT_LINE(RPAD('CHANGED_AT', 16) || RPAD('CHANGED_BY', 18) || RPAD('ACTION', 15) || RPAD('TABLE', 22) || 'NEW_VALUE');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 95, '-'));
        FOR r IN c_log LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.ts, 16) || RPAD(r.changed_by, 18) || RPAD(r.action_type, 15)
                || RPAD(r.table_name, 22) || NVL(r.new_value, '-')
            );
        END LOOP;
    END print_audit_log;

END pkg_admin;
/

-- ============================================================================
-- PACKAGE 6: pkg_analytics (Functions & cursor-based reporting procedures)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_analytics AS
    FUNCTION fn_country_refugees(p_asylum_code IN VARCHAR2, p_year IN NUMBER) RETURN NUMBER;
    FUNCTION fn_yoy_pct_change(p_prev IN NUMBER, p_curr IN NUMBER) RETURN NUMBER;

    PROCEDURE print_rwanda_summary(p_user_id IN NUMBER);
    PROCEDURE print_active_alerts(p_user_id IN NUMBER, p_limit IN NUMBER DEFAULT 10);
END pkg_analytics;
/

CREATE OR REPLACE PACKAGE BODY pkg_analytics AS

    FUNCTION fn_country_refugees(p_asylum_code IN VARCHAR2, p_year IN NUMBER) RETURN NUMBER IS
        v_tot NUMBER;
    BEGIN
        SELECT NVL(SUM(refugees), 0)
          INTO v_tot
          FROM displacement_records
         WHERE asylum_code = UPPER(p_asylum_code)
           AND stat_year   = p_year
           AND status     <> 'REJECTED';
        RETURN v_tot;
    END fn_country_refugees;

    FUNCTION fn_yoy_pct_change(p_prev IN NUMBER, p_curr IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF NVL(p_prev, 0) <= 0 THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(((p_curr - p_prev) / p_prev) * 100, 2);
    END fn_yoy_pct_change;

    PROCEDURE print_rwanda_summary(p_user_id IN NUMBER) IS
        CURSOR c_rwa IS
            SELECT stat_year, total_refugees, total_asylum_seekers, total_displaced, origin_count
              FROM country_annual_summary
             WHERE asylum_code = 'RWA'
             ORDER BY stat_year;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');
        DBMS_OUTPUT.PUT_LINE('=== RWANDA ANNUAL DISPLACEMENT SUMMARY ===');
        DBMS_OUTPUT.PUT_LINE(RPAD('YEAR', 8) || RPAD('REFUGEES', 14) || RPAD('ASYLUM_SEEK', 15) || RPAD('TOTAL_DISP', 15) || 'ORIGINS');
        FOR r IN c_rwa LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.stat_year, 8)
                || RPAD(TO_CHAR(r.total_refugees, 'FM999,999,999'), 14)
                || RPAD(TO_CHAR(r.total_asylum_seekers, 'FM999,999,999'), 15)
                || RPAD(TO_CHAR(r.total_displaced, 'FM999,999,999'), 15)
                || r.origin_count
            );
        END LOOP;
    END print_rwanda_summary;

    PROCEDURE print_active_alerts(p_user_id IN NUMBER, p_limit IN NUMBER DEFAULT 10) IS
        CURSOR c_al IS
            SELECT stat_year, origin_code, asylum_code, alert_type, abs_change, pct_change, severity
              FROM displacement_alerts
             WHERE alert_status = 'OPEN'
             ORDER BY stat_year DESC, abs_change DESC
             FETCH FIRST p_limit ROWS ONLY;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');
        DBMS_OUTPUT.PUT_LINE('=== TOP ACTIVE EARLY-WARNING ALERTS ===');
        FOR r IN c_al LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.stat_year || ' | ' || r.origin_code || ' -> ' || r.asylum_code
                || ' | ' || RPAD(r.alert_type, 18)
                || ' | +' || TO_CHAR(r.abs_change, 'FM999,999,999')
                || ' (+' || r.pct_change || '%) | ' || r.severity
            );
        END LOOP;
    END print_active_alerts;

END pkg_analytics;
/

PROMPT 05_packages_load_ops_analytics.sql completed.
