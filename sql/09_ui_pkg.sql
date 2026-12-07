SET DEFINE OFF
-- =====================================================================
-- File    : 09_ui_pkg.sql
-- Purpose : OPTION B interface - one procedure per user action, run in
--           SQL Developer with  SET SERVEROUTPUT ON.
--           Every procedure prints a clear [OK] result or a clear error
--           ([ACCESS DENIED] / [RULE BROKEN] / [ERROR]) with the PL/SQL
--           error code and message. All rules live in the other packages.
--
-- Start with:   EXEC agri_ui_pkg.menu(3);   -- 1 admin, 2 officer, 3 data entry, 4 inactive
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_ui_pkg AS
    PROCEDURE menu(p_user_id IN NUMBER);

    -- DATA_ENTRY
    PROCEDURE register_farmer(p_user_id IN NUMBER, p_national_id IN VARCHAR2, p_full_name IN VARCHAR2,
                              p_gender IN VARCHAR2, p_phone IN VARCHAR2, p_district IN VARCHAR2);
    PROCEDURE register_plot(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_code IN VARCHAR2, p_area_ha IN NUMBER);
    PROCEDURE record_production(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_id IN NUMBER, p_crop IN VARCHAR2,
                                p_year IN NUMBER, p_season IN VARCHAR2, p_planting_date IN DATE, p_harvest_date IN DATE,
                                p_harvest_qty_kg IN NUMBER, p_fertilizer_kg IN NUMBER DEFAULT 0);
    PROCEDURE record_sale(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                          p_price_per_kg IN NUMBER, p_date IN DATE DEFAULT TRUNC(SYSDATE));
    PROCEDURE record_storage(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                             p_date IN DATE DEFAULT TRUNC(SYSDATE));
    PROCEDURE record_loss(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                          p_cause IN VARCHAR2, p_date IN DATE DEFAULT TRUNC(SYSDATE));
    -- AGRI_OFFICER
    PROCEDURE verify_production(p_user_id IN NUMBER, p_production_id IN NUMBER, p_decision IN VARCHAR2 DEFAULT 'VERIFIED');
    PROCEDURE list_alerts(p_user_id IN NUMBER, p_status IN VARCHAR2 DEFAULT 'OPEN', p_type IN VARCHAR2 DEFAULT NULL);
    PROCEDURE review_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER, p_status IN VARCHAR2, p_note IN VARCHAR2);
    -- REPORTS (questions 1-5), PREDICTION
    PROCEDURE report_top_crops(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_district IN VARCHAR2 DEFAULT NULL);
    PROCEDURE report_loss_rates(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025);
    PROCEDURE report_fertilizer_yield(p_user_id IN NUMBER);
    PROCEDURE report_sold_stored_lost(p_user_id IN NUMBER);
    PROCEDURE report_lowest_yields(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_crop IN VARCHAR2 DEFAULT NULL);
    PROCEDURE report_recorded_production(p_user_id IN NUMBER);
    PROCEDURE run_forecast(p_user_id IN NUMBER, p_season IN VARCHAR2 DEFAULT 'A', p_target_year IN NUMBER DEFAULT 2026);
    PROCEDURE show_forecast(p_user_id IN NUMBER, p_district IN VARCHAR2, p_crop IN VARCHAR2, p_season IN VARCHAR2 DEFAULT 'A');
    PROCEDURE forecast_accuracy(p_user_id IN NUMBER);
    -- ADMIN
    PROCEDURE etl_load(p_user_id IN NUMBER);
    PROCEDURE etl_report(p_user_id IN NUMBER);
    PROCEDURE create_user(p_user_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role IN VARCHAR2);
    PROCEDURE set_user_status(p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_status IN VARCHAR2);
    PROCEDURE change_user_role(p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_role IN VARCHAR2);
    PROCEDURE grant_permission(p_user_id IN NUMBER, p_role IN VARCHAR2, p_action IN VARCHAR2);
    PROCEDURE revoke_permission(p_user_id IN NUMBER, p_role IN VARCHAR2, p_action IN VARCHAR2);
    PROCEDURE audit_trail(p_user_id IN NUMBER, p_rows IN NUMBER DEFAULT 20);
    -- AI assistant from PL/SQL (needs 11_ai_pkg.sql + the SYS network ACL in 00_optional_sys_setup.sql)
    PROCEDURE ask_ai(p_user_id IN NUMBER, p_question IN VARCHAR2);
    -- NUMBERED MENU for SQL Developer (sql/menu.sql asks for the option and details in pop-ups)
    PROCEDURE options(p_user_id IN NUMBER);
    PROCEDURE run_option(p_user_id IN NUMBER, p_option IN NUMBER, p_details IN VARCHAR2 DEFAULT NULL);
END agri_ui_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_ui_pkg AS

    -- prints any error in a clear, consistent format
    PROCEDURE show_error IS
        v_code NUMBER := SQLCODE;
        v_msg  VARCHAR2(4000) := SQLERRM;
        v_kind VARCHAR2(20);
    BEGIN
        ROLLBACK;
        v_kind := CASE
                    WHEN v_code IN (-20004, -20005)       THEN 'INVALID INPUT'
                    WHEN v_code IN (-20006, -20007)       THEN 'NOT ALLOWED'
                    WHEN v_code BETWEEN -20009 AND -20001 THEN 'ACCESS DENIED'
                    WHEN v_code BETWEEN -20029 AND -20010 THEN 'RULE BROKEN'
                    WHEN v_code BETWEEN -20039 AND -20030 THEN 'ETL ERROR'
                    WHEN v_code BETWEEN -20049 AND -20040 THEN 'NO DATA'
                    WHEN v_code BETWEEN -20059 AND -20050 THEN 'AI UNAVAILABLE'
                    ELSE 'ERROR' END;
        -- keep only the first line of the Oracle message (drop ORA-06512 stack lines)
        IF INSTR(v_msg, CHR(10)) > 0 THEN v_msg := SUBSTR(v_msg, 1, INSTR(v_msg, CHR(10)) - 1); END IF;
        DBMS_OUTPUT.PUT_LINE('[' || v_kind || '] ' || v_msg);
    END show_error;

    PROCEDURE ok(p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('[OK] ' || p_text);
    END ok;

    PROCEDURE action_header(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        v_name VARCHAR2(50);
    BEGIN
        SELECT MAX(username || ' (' || role_code || ')') INTO v_name FROM system_users WHERE user_id = p_user_id;
        DBMS_OUTPUT.PUT_LINE('>> ' || p_action || '  by ' || NVL(v_name, 'user ' || p_user_id));
    END action_header;

    -- ------------------------------------------------------------------ MENU
    PROCEDURE menu(p_user_id IN NUMBER) IS
        v_user system_users%ROWTYPE;
        CURSOR c_actions(cp_role VARCHAR2) IS
            SELECT action_code FROM role_permissions WHERE role_code = cp_role ORDER BY action_code;
        FUNCTION hint(p_action VARCHAR2) RETURN VARCHAR2 IS
        BEGIN
            RETURN CASE p_action
              WHEN 'REGISTER_FARMER'     THEN 'register_farmer(uid, ''1199780012345678'', ''Name'', ''F'', ''0788...'', ''Musanze'')'
              WHEN 'REGISTER_PLOT'       THEN 'register_plot(uid, farmer_id, ''PLOT-CODE'', area_ha)'
              WHEN 'RECORD_PRODUCTION'   THEN 'record_production(uid, farmer_id, plot_id, ''Maize'', 2026, ''A'', plant_dt, harvest_dt, kg)'
              WHEN 'RECORD_POST_HARVEST' THEN 'record_sale / record_storage / record_loss(uid, production_id, kg, ...)'
              WHEN 'VERIFY_PRODUCTION'   THEN 'verify_production(uid, production_id, ''VERIFIED''|''REJECTED'')'
              WHEN 'REVIEW_ALERT'        THEN 'list_alerts(uid) / review_alert(uid, alert_id, ''REVIEWED''|''CLOSED'', note)'
              WHEN 'VIEW_REPORTS'        THEN 'report_top_crops / report_loss_rates / report_fertilizer_yield / report_sold_stored_lost / report_lowest_yields(uid)'
              WHEN 'RUN_FORECAST'        THEN 'run_forecast(uid, ''A'') / show_forecast(uid, district, crop) / forecast_accuracy(uid)'
              WHEN 'ASK_SYSTEM'          THEN 'ask_ai(uid, ''question'')  or  python python/ask_system.py --user uid "question"'
              WHEN 'RUN_ETL'             THEN 'etl_load(uid) / etl_report(uid)'
              WHEN 'MANAGE_USERS'        THEN 'create_user / set_user_status / change_user_role / grant_permission / revoke_permission'
              WHEN 'MANAGE_REFERENCE'    THEN 'agri_ops_pkg.add_crop / add_crop_alias'
              WHEN 'VIEW_AUDIT'          THEN 'audit_trail(uid, rows)'
              ELSE '' END;
        END hint;
    BEGIN
        BEGIN
            SELECT * INTO v_user FROM system_users WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20001, 'Access denied: user id ' || p_user_id || ' does not exist.');
        END;
        agri_security_pkg.verify_active(p_user_id);

        DBMS_OUTPUT.PUT_LINE(RPAD('=', 88, '='));
        DBMS_OUTPUT.PUT_LINE(' AGRICULTURAL PRODUCTION MANAGEMENT SYSTEM  -  NISR Seasonal Agricultural Survey 2021-2025');
        DBMS_OUTPUT.PUT_LINE(' User: ' || v_user.full_name || ' (' || v_user.username || ')   Role: ' || v_user.role_code ||
                             '   Status: ' || v_user.account_status);
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 88, '='));
        DBMS_OUTPUT.PUT_LINE(' Actions you are allowed to perform (EXEC agri_ui_pkg.<procedure>):');
        FOR r IN c_actions(v_user.role_code) LOOP
            DBMS_OUTPUT.PUT_LINE('  - ' || RPAD(r.action_code, 20) || hint(r.action_code));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 88, '-'));
    EXCEPTION
        WHEN OTHERS THEN show_error;
    END menu;

    -- ------------------------------------------------------------------ DATA_ENTRY
    PROCEDURE register_farmer(p_user_id IN NUMBER, p_national_id IN VARCHAR2, p_full_name IN VARCHAR2,
                              p_gender IN VARCHAR2, p_phone IN VARCHAR2, p_district IN VARCHAR2) IS
        v_id NUMBER;
    BEGIN
        action_header(p_user_id, 'REGISTER FARMER ' || p_full_name);
        agri_ops_pkg.register_farmer(p_user_id, p_national_id, p_full_name, p_gender, p_phone, p_district, v_id);
        ok('Farmer registered with farmer_id = ' || v_id);
    EXCEPTION WHEN OTHERS THEN show_error;
    END register_farmer;

    PROCEDURE register_plot(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_code IN VARCHAR2, p_area_ha IN NUMBER) IS
        v_id NUMBER; v_cnt NUMBER; v_area NUMBER;
    BEGIN
        action_header(p_user_id, 'REGISTER PLOT ' || p_plot_code);
        agri_ops_pkg.register_plot(p_user_id, p_farmer_id, p_plot_code, p_area_ha, v_id);
        SELECT plot_count, total_area_ha INTO v_cnt, v_area FROM farmers WHERE farmer_id = p_farmer_id;
        ok('Plot registered with plot_id = ' || v_id || '. Farmer now has ' || v_cnt || ' plot(s), ' || v_area || ' ha (updated by trigger).');
    EXCEPTION WHEN OTHERS THEN show_error;
    END register_plot;

    PROCEDURE record_production(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_id IN NUMBER, p_crop IN VARCHAR2,
                                p_year IN NUMBER, p_season IN VARCHAR2, p_planting_date IN DATE, p_harvest_date IN DATE,
                                p_harvest_qty_kg IN NUMBER, p_fertilizer_kg IN NUMBER DEFAULT 0) IS
        v_id NUMBER; v_yield NUMBER;
    BEGIN
        action_header(p_user_id, 'RECORD PRODUCTION ' || p_crop || ' ' || p_harvest_qty_kg || ' kg');
        agri_ops_pkg.record_production(p_user_id, p_farmer_id, p_plot_id, p_crop, p_year, p_season,
                                       p_planting_date, p_harvest_date, p_harvest_qty_kg, p_fertilizer_kg, v_id);
        SELECT yield_kg_ha INTO v_yield FROM crop_production WHERE production_id = v_id;
        ok('Production recorded with production_id = ' || v_id || ', status PENDING, yield ' || v_yield || ' kg/ha (filled by trigger).');
    EXCEPTION WHEN OTHERS THEN show_error;
    END record_production;

    PROCEDURE post_event(p_user_id IN NUMBER, p_production_id IN NUMBER, p_type IN VARCHAR2, p_qty_kg IN NUMBER,
                         p_date IN DATE, p_price IN NUMBER, p_cause IN VARCHAR2) IS
        v_id NUMBER; v_rate NUMBER; v_status VARCHAR2(10); v_alerts NUMBER;
    BEGIN
        action_header(p_user_id, 'RECORD ' || p_type || ' ' || p_qty_kg || ' kg on production ' || p_production_id);
        agri_ops_pkg.record_post_harvest(p_user_id, p_production_id, p_type, p_qty_kg, p_date, p_price, p_cause, v_id);
        v_rate := agri_ops_pkg.loss_rate_pct(p_production_id);
        SELECT production_status INTO v_status FROM crop_production WHERE production_id = p_production_id;
        SELECT COUNT(*) INTO v_alerts FROM alerts WHERE production_id = p_production_id AND alert_status <> 'CLOSED';
        ok(p_type || ' recorded (event_id ' || v_id || '). Loss rate now ' || v_rate || '%, unallocated ' ||
           agri_ops_pkg.unallocated_kg(p_production_id) || ' kg, status ' || v_status ||
           CASE WHEN v_alerts > 0 THEN ', LOSS ALERT OPEN for the officer' END || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END post_event;

    PROCEDURE record_sale(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                          p_price_per_kg IN NUMBER, p_date IN DATE DEFAULT TRUNC(SYSDATE)) IS
    BEGIN
        post_event(p_user_id, p_production_id, 'SALE', p_qty_kg, p_date, p_price_per_kg, NULL);
    END record_sale;

    PROCEDURE record_storage(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                             p_date IN DATE DEFAULT TRUNC(SYSDATE)) IS
    BEGIN
        post_event(p_user_id, p_production_id, 'STORAGE', p_qty_kg, p_date, NULL, NULL);
    END record_storage;

    PROCEDURE record_loss(p_user_id IN NUMBER, p_production_id IN NUMBER, p_qty_kg IN NUMBER,
                          p_cause IN VARCHAR2, p_date IN DATE DEFAULT TRUNC(SYSDATE)) IS
    BEGIN
        post_event(p_user_id, p_production_id, 'LOSS', p_qty_kg, p_date, NULL, p_cause);
    END record_loss;

    -- ------------------------------------------------------------------ AGRI_OFFICER
    PROCEDURE verify_production(p_user_id IN NUMBER, p_production_id IN NUMBER, p_decision IN VARCHAR2 DEFAULT 'VERIFIED') IS
    BEGIN
        action_header(p_user_id, 'DECIDE PRODUCTION ' || p_production_id || ' -> ' || UPPER(p_decision));
        agri_ops_pkg.verify_production(p_user_id, p_production_id, p_decision);
        ok('Production ' || p_production_id || ' is now ' || UPPER(p_decision) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END verify_production;

    PROCEDURE list_alerts(p_user_id IN NUMBER, p_status IN VARCHAR2 DEFAULT 'OPEN', p_type IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        agri_analytics_pkg.show_alerts(p_user_id, p_status, 15, p_type);
    EXCEPTION WHEN OTHERS THEN show_error;
    END list_alerts;

    PROCEDURE review_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER, p_status IN VARCHAR2, p_note IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'REVIEW ALERT ' || p_alert_id || ' -> ' || UPPER(p_status));
        agri_ops_pkg.review_alert(p_user_id, p_alert_id, p_status, p_note);
        ok('Alert ' || p_alert_id || ' is now ' || UPPER(p_status) || ' (review time and reviewer stamped by trigger).');
    EXCEPTION WHEN OTHERS THEN show_error;
    END review_alert;

    -- ------------------------------------------------------------------ REPORTS / PREDICTION
    PROCEDURE report_top_crops(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_district IN VARCHAR2 DEFAULT NULL) IS
    BEGIN agri_analytics_pkg.q1_top_crops(p_user_id, p_year, p_district);
    EXCEPTION WHEN OTHERS THEN show_error; END report_top_crops;

    PROCEDURE report_loss_rates(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025) IS
    BEGIN agri_analytics_pkg.q2_loss_rates(p_user_id, p_year);
    EXCEPTION WHEN OTHERS THEN show_error; END report_loss_rates;

    PROCEDURE report_fertilizer_yield(p_user_id IN NUMBER) IS
    BEGIN agri_analytics_pkg.q3_fertilizer_vs_yield(p_user_id);
    EXCEPTION WHEN OTHERS THEN show_error; END report_fertilizer_yield;

    PROCEDURE report_sold_stored_lost(p_user_id IN NUMBER) IS
    BEGIN agri_analytics_pkg.q4_sold_stored_lost(p_user_id);
    EXCEPTION WHEN OTHERS THEN show_error; END report_sold_stored_lost;

    PROCEDURE report_lowest_yields(p_user_id IN NUMBER, p_year IN NUMBER DEFAULT 2025, p_crop IN VARCHAR2 DEFAULT NULL) IS
    BEGIN agri_analytics_pkg.q5_lowest_yields(p_user_id, p_year, p_crop);
    EXCEPTION WHEN OTHERS THEN show_error; END report_lowest_yields;

    PROCEDURE report_recorded_production(p_user_id IN NUMBER) IS
    BEGIN agri_analytics_pkg.show_recorded_production(p_user_id);
    EXCEPTION WHEN OTHERS THEN show_error; END report_recorded_production;

    PROCEDURE run_forecast(p_user_id IN NUMBER, p_season IN VARCHAR2 DEFAULT 'A', p_target_year IN NUMBER DEFAULT 2026) IS
    BEGIN
        action_header(p_user_id, 'RUN FORECAST Season ' || p_season || ' ' || p_target_year);
        agri_analytics_pkg.run_forecasts(p_user_id, p_season, p_target_year);
    EXCEPTION WHEN OTHERS THEN show_error; END run_forecast;

    PROCEDURE show_forecast(p_user_id IN NUMBER, p_district IN VARCHAR2, p_crop IN VARCHAR2, p_season IN VARCHAR2 DEFAULT 'A') IS
    BEGIN agri_analytics_pkg.print_forecast(p_user_id, p_district, p_crop, p_season);
    EXCEPTION WHEN OTHERS THEN show_error; END show_forecast;

    PROCEDURE forecast_accuracy(p_user_id IN NUMBER) IS
    BEGIN agri_analytics_pkg.print_forecast_accuracy(p_user_id);
    EXCEPTION WHEN OTHERS THEN show_error; END forecast_accuracy;

    -- ------------------------------------------------------------------ ADMIN
    PROCEDURE etl_load(p_user_id IN NUMBER) IS
        v_run NUMBER;
    BEGIN
        action_header(p_user_id, 'ETL LOAD of STG_NISR_RAW');
        agri_etl_pkg.run_load(p_user_id, v_run);
        ok('ETL run ' || v_run || ' completed.');
        agri_etl_pkg.print_load_report(p_user_id, v_run);
    EXCEPTION WHEN OTHERS THEN show_error;
    END etl_load;

    PROCEDURE etl_report(p_user_id IN NUMBER) IS
    BEGIN agri_etl_pkg.print_load_report(p_user_id);
    EXCEPTION WHEN OTHERS THEN show_error; END etl_report;

    PROCEDURE create_user(p_user_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role IN VARCHAR2) IS
        v_id NUMBER;
    BEGIN
        action_header(p_user_id, 'CREATE USER ' || p_username);
        agri_security_pkg.create_user(p_user_id, p_username, p_full_name, p_role, v_id);
        ok('User ' || LOWER(p_username) || ' created with user_id = ' || v_id || ' and role ' || UPPER(p_role) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END create_user;

    PROCEDURE set_user_status(p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_status IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'SET STATUS of user ' || p_target_user_id || ' -> ' || UPPER(p_status));
        agri_security_pkg.set_account_status(p_user_id, p_target_user_id, p_status);
        ok('User ' || p_target_user_id || ' is now ' || UPPER(p_status) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END set_user_status;

    PROCEDURE change_user_role(p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_role IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'CHANGE ROLE of user ' || p_target_user_id || ' -> ' || UPPER(p_role));
        agri_security_pkg.change_role(p_user_id, p_target_user_id, p_role);
        ok('User ' || p_target_user_id || ' now has role ' || UPPER(p_role) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END change_user_role;

    PROCEDURE grant_permission(p_user_id IN NUMBER, p_role IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'GRANT ' || UPPER(p_action) || ' TO ' || UPPER(p_role));
        agri_security_pkg.grant_permission(p_user_id, p_role, p_action);
        ok(UPPER(p_role) || ' can now perform ' || UPPER(p_action) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END grant_permission;

    PROCEDURE revoke_permission(p_user_id IN NUMBER, p_role IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'REVOKE ' || UPPER(p_action) || ' FROM ' || UPPER(p_role));
        agri_security_pkg.revoke_permission(p_user_id, p_role, p_action);
        ok(UPPER(p_role) || ' can no longer perform ' || UPPER(p_action) || '.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END revoke_permission;

    PROCEDURE audit_trail(p_user_id IN NUMBER, p_rows IN NUMBER DEFAULT 20) IS
    BEGIN agri_analytics_pkg.show_audit(p_user_id, p_rows);
    EXCEPTION WHEN OTHERS THEN show_error; END audit_trail;

    PROCEDURE ask_ai(p_user_id IN NUMBER, p_question IN VARCHAR2) IS
    BEGIN
        action_header(p_user_id, 'ASK THE AI ASSISTANT');
        -- dynamic call so this package still compiles if 11_ai_pkg.sql is not installed
        EXECUTE IMMEDIATE 'BEGIN agri_ai_pkg.ask(:u, :q); END;' USING p_user_id, p_question;
    EXCEPTION WHEN OTHERS THEN show_error; END ask_ai;

    -- ------------------------------------------------------------------ NUMBERED MENU
    -- option number -> required action, label, details expected (separated by |)
    FUNCTION opt_action(n IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE n WHEN 1 THEN 'VIEW_REPORTS' WHEN 2 THEN 'VIEW_REPORTS' WHEN 3 THEN 'VIEW_REPORTS'
            WHEN 4 THEN 'VIEW_REPORTS' WHEN 5 THEN 'VIEW_REPORTS' WHEN 6 THEN 'RUN_FORECAST' WHEN 7 THEN 'RUN_FORECAST'
            WHEN 8 THEN 'REVIEW_ALERT' WHEN 9 THEN 'REVIEW_ALERT' WHEN 10 THEN 'VERIFY_PRODUCTION' WHEN 11 THEN 'VIEW_REPORTS'
            WHEN 12 THEN 'REGISTER_FARMER' WHEN 13 THEN 'REGISTER_PLOT' WHEN 14 THEN 'RECORD_PRODUCTION'
            WHEN 15 THEN 'RECORD_POST_HARVEST' WHEN 16 THEN 'RECORD_POST_HARVEST' WHEN 17 THEN 'RECORD_POST_HARVEST'
            WHEN 18 THEN 'ASK_SYSTEM' WHEN 19 THEN 'RUN_ETL' WHEN 20 THEN 'VIEW_AUDIT' WHEN 21 THEN 'MANAGE_USERS'
            WHEN 22 THEN 'MANAGE_USERS' END;
    END opt_action;

    FUNCTION opt_label(n IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE n
            WHEN 1  THEN 'Q1 Top crops by district          details: year | district   (e.g. 2025 | Musanze)'
            WHEN 2  THEN 'Q2 Post-harvest loss rates        details: year'
            WHEN 3  THEN 'Q3 Fertilizer vs yield            details: (none)'
            WHEN 4  THEN 'Q4 Sold / stored / lost           details: (none)'
            WHEN 5  THEN 'Q5 Lowest-yield districts         details: year | crop       (e.g. 2025 | Maize)'
            WHEN 6  THEN 'Forecast 2026 for one series      details: district | crop | season (e.g. Musanze | Irish potato | B)'
            WHEN 7  THEN 'Forecast accuracy (MA vs trend)   details: (none)'
            WHEN 8  THEN 'List alerts                       details: status | type (e.g. OPEN | LOSS_RATE)'
            WHEN 9  THEN 'Review an alert                   details: alert_id | REVIEWED or CLOSED | note'
            WHEN 10 THEN 'Verify / reject a harvest record  details: production_id | VERIFIED or REJECTED'
            WHEN 11 THEN 'Farm records entered (sold/lost)  details: (none)'
            WHEN 12 THEN 'Register a farmer                 details: national_id | full name | F or M | phone | district'
            WHEN 13 THEN 'Register a plot                   details: farmer_id | plot code | area ha'
            WHEN 14 THEN 'Record a harvest                  details: farmer_id | plot_id | crop | year | season | planting DD-MM-YYYY | harvest DD-MM-YYYY | kg'
            WHEN 15 THEN 'Record a SALE                     details: production_id | kg | price per kg'
            WHEN 16 THEN 'Record STORAGE                    details: production_id | kg'
            WHEN 17 THEN 'Record a LOSS                     details: production_id | kg | cause'
            WHEN 18 THEN 'Ask the AI assistant              details: your question'
            WHEN 19 THEN 'ETL load / reject report          details: (none)'
            WHEN 20 THEN 'History (audit trail)             details: number of rows'
            WHEN 21 THEN 'Create a user                     details: username | full name | role'
            WHEN 22 THEN 'Activate / deactivate a user      details: user_id | ACTIVE or INACTIVE' END;
    END opt_label;

    PROCEDURE options(p_user_id IN NUMBER) IS
        v_name VARCHAR2(200);
    BEGIN
        agri_security_pkg.verify_active(p_user_id);
        SELECT full_name || ' (' || username || ', ' || role_code || ')' INTO v_name FROM system_users WHERE user_id = p_user_id;
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 100, '='));
        DBMS_OUTPUT.PUT_LINE(' AGRICULTURAL PRODUCTION MANAGEMENT SYSTEM  -  logged in as ' || v_name);
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 100, '='));
        FOR n IN 1 .. 22 LOOP
            IF agri_security_pkg.has_permission(p_user_id, opt_action(n)) = 'Y' THEN
                DBMS_OUTPUT.PUT_LINE(LPAD(n, 3) || '. ' || opt_label(n));
            END IF;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
        DBMS_OUTPUT.PUT_LINE(' Separate details with  |   Leave details empty to use the defaults.');
    EXCEPTION WHEN OTHERS THEN show_error;
    END options;

    PROCEDURE run_option(p_user_id IN NUMBER, p_option IN NUMBER, p_details IN VARCHAR2 DEFAULT NULL) IS
        FUNCTION d(k IN PLS_INTEGER) RETURN VARCHAR2 IS          -- k-th detail, trimmed
        BEGIN
            RETURN TRIM(REGEXP_SUBSTR(p_details, '([^|]*)(\||$)', 1, k, NULL, 1));
        END d;
        FUNCTION dt(k IN PLS_INTEGER) RETURN DATE IS
        BEGIN
            RETURN TO_DATE(d(k), 'DD-MM-YYYY');
        EXCEPTION WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20005, 'Date "' || d(k) || '" must be written DD-MM-YYYY, e.g. 15-02-2026.');
        END dt;
        FUNCTION num(k IN PLS_INTEGER) RETURN NUMBER IS
        BEGIN
            RETURN TO_NUMBER(d(k));
        EXCEPTION WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20005, 'Detail ' || k || ' ("' || d(k) || '") must be a number.');
        END num;
    BEGIN
        IF p_option IS NULL OR p_option NOT BETWEEN 1 AND 22 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Choose an option number from the menu (1-22).');
        END IF;
        CASE p_option
            WHEN 1  THEN report_top_crops(p_user_id, NVL(num(1), 2025), d(2));
            WHEN 2  THEN report_loss_rates(p_user_id, NVL(num(1), 2025));
            WHEN 3  THEN report_fertilizer_yield(p_user_id);
            WHEN 4  THEN report_sold_stored_lost(p_user_id);
            WHEN 5  THEN report_lowest_yields(p_user_id, NVL(num(1), 2025), d(2));
            WHEN 6  THEN show_forecast(p_user_id, NVL(d(1), 'Musanze'), NVL(d(2), 'Irish potato'), NVL(d(3), 'A'));
            WHEN 7  THEN forecast_accuracy(p_user_id);
            WHEN 8  THEN list_alerts(p_user_id, NVL(d(1), 'OPEN'), d(2));
            WHEN 9  THEN review_alert(p_user_id, num(1), d(2), d(3));
            WHEN 10 THEN verify_production(p_user_id, num(1), NVL(d(2), 'VERIFIED'));
            WHEN 11 THEN report_recorded_production(p_user_id);
            WHEN 12 THEN register_farmer(p_user_id, d(1), d(2), d(3), d(4), d(5));
            WHEN 13 THEN register_plot(p_user_id, num(1), d(2), num(3));
            WHEN 14 THEN record_production(p_user_id, num(1), num(2), d(3), num(4), d(5), dt(6), dt(7), num(8));
            WHEN 15 THEN record_sale(p_user_id, num(1), num(2), num(3));
            WHEN 16 THEN record_storage(p_user_id, num(1), num(2));
            WHEN 17 THEN record_loss(p_user_id, num(1), num(2), d(3));
            WHEN 18 THEN ask_ai(p_user_id, p_details);
            WHEN 19 THEN etl_report(p_user_id);
            WHEN 20 THEN audit_trail(p_user_id, NVL(num(1), 20));
            WHEN 21 THEN create_user(p_user_id, d(1), d(2), d(3));
            WHEN 22 THEN set_user_status(p_user_id, num(1), d(2));
        END CASE;
    EXCEPTION WHEN OTHERS THEN show_error;
    END run_option;

END agri_ui_pkg;
/
SHOW ERRORS
PROMPT === 09_ui_pkg.sql completed ===
