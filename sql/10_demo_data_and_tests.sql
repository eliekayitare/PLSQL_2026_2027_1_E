SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200 FEEDBACK OFF
-- =====================================================================
-- File    : 10_demo_data_and_tests.sql
-- Purpose : 1) Enter SIMULATED_DEMO farmer records THROUGH THE PACKAGES
--              (so every rule and trigger really runs)
--           2) Show every business rule, role check and trigger working,
--              including the clear error messages.
-- Users   : 1 admin_danny (ADMIN)      2 officer_aline (AGRI_OFFICER)
--           3 entry_jean (DATA_ENTRY)  4 officer_eric (INACTIVE)
--           5 entry_grace (DATA_ENTRY)
-- =====================================================================

PROMPT
PROMPT ############ PART 1 - DEMO DATA (SIMULATED_DEMO, entered by data entry officers) ############
BEGIN
    agri_ui_pkg.register_farmer(3, '1198070012345671', 'Uwimana Claudine',  'F', '0788100001', 'Musanze');
    agri_ui_pkg.register_farmer(3, '1197580023456782', 'Habimana Jean',     'M', '0788100002', 'Musanze');
    agri_ui_pkg.register_farmer(3, '1199070034567893', 'Mukeshimana Alice', 'F', '0788100003', 'Nyagatare');
    agri_ui_pkg.register_farmer(5, '1198580045678904', 'Niyonzima Eric',    'M', '0788100004', 'Nyagatare');
    agri_ui_pkg.register_farmer(5, '1200070056789015', 'Ingabire Diane',    'F', '0788100005', 'Huye');
    agri_ui_pkg.register_farmer(5, '1197070067890126', 'Nshimiyimana Paul', 'M', '0788100006', 'Bugesera');

    agri_ui_pkg.register_plot(3, 1, 'MUS-001-A', 0.50);
    agri_ui_pkg.register_plot(3, 1, 'MUS-001-B', 0.25);
    agri_ui_pkg.register_plot(3, 2, 'MUS-002-A', 1.20);
    agri_ui_pkg.register_plot(3, 3, 'NYA-003-A', 2.00);
    agri_ui_pkg.register_plot(5, 4, 'NYA-004-A', 1.50);
    agri_ui_pkg.register_plot(5, 5, 'HUY-005-A', 0.40);
    agri_ui_pkg.register_plot(5, 6, 'BUG-006-A', 0.80);

    -- Season A 2025 (planted Sep-Oct 2024, harvested Jan-Feb 2025)
    agri_ui_pkg.record_production(3, 1, 1, 'Irish potato', 2025, 'A', DATE '2024-09-20', DATE '2025-01-15', 6200, 150);
    agri_ui_pkg.record_production(3, 1, 2, 'Maize',        2025, 'A', DATE '2024-09-25', DATE '2025-02-05',  480,  25);
    agri_ui_pkg.record_production(3, 2, 3, 'Irish potato', 2025, 'A', DATE '2024-09-18', DATE '2025-01-20', 9800, 300);
    agri_ui_pkg.record_production(3, 3, 4, 'Maize',        2025, 'A', DATE '2024-10-01', DATE '2025-02-10', 4100, 100);
    agri_ui_pkg.record_production(5, 4, 5, 'Bush bean',    2025, 'A', DATE '2024-09-28', DATE '2025-01-10',  900,   0);
    agri_ui_pkg.record_production(5, 5, 6, 'Sweet potato',2025, 'A', DATE '2024-10-05', DATE '2025-02-20', 3300,   0);
    agri_ui_pkg.record_production(5, 6, 7, 'Cassava',      2025, 'A', DATE '2024-09-10', DATE '2025-02-25', 9500,  40);
    -- Season B 2025 (planted Mar, harvested Jun-Jul)
    agri_ui_pkg.record_production(3, 3, 4, 'Bush bean',    2025, 'B', DATE '2025-03-05', DATE '2025-06-20', 1400,  60);
    agri_ui_pkg.record_production(5, 4, 5, 'Maize',        2025, 'B', DATE '2025-03-01', DATE '2025-07-02', 2700,  90);

    -- post-harvest events
    agri_ui_pkg.record_sale   (3, 1, 4000, 350, DATE '2025-01-25');
    agri_ui_pkg.record_storage(3, 1, 1900,      DATE '2025-01-26');
    agri_ui_pkg.record_loss   (3, 1,  300, 'Rotting in storage', DATE '2025-02-10');   -- 4.8%  -> no alert
    agri_ui_pkg.record_sale   (3, 3, 6000, 330, DATE '2025-02-01');
    agri_ui_pkg.record_loss   (3, 3, 2500, 'Late blight after harvest, no cold storage', DATE '2025-02-03'); -- 25.5% -> ALERT + FLAGGED
    agri_ui_pkg.record_sale   (3, 4, 2500, 380, DATE '2025-02-20');
    agri_ui_pkg.record_storage(3, 4, 1200,      DATE '2025-02-21');
    agri_ui_pkg.record_loss   (3, 4,  400, 'Weevils in storage', DATE '2025-04-10');   -- 9.8%
    agri_ui_pkg.record_sale   (5, 5,  500, 900, DATE '2025-01-20');
    agri_ui_pkg.record_loss   (5, 5,  250, 'Moisture during drying', DATE '2025-01-22'); -- 27.8% -> ALERT
    agri_ui_pkg.record_sale   (5, 6, 2000, 250, DATE '2025-03-01');
    agri_ui_pkg.record_sale   (5, 7, 7000, 180, DATE '2025-03-05');
    agri_ui_pkg.record_storage(5, 7, 2000,      DATE '2025-03-06');
    agri_ui_pkg.record_sale   (3, 8,  900, 850, DATE '2025-07-01');
    agri_ui_pkg.record_storage(5, 9, 1800,      DATE '2025-07-10');

    -- officer decisions
    agri_ui_pkg.verify_production(2, 1, 'VERIFIED');
    agri_ui_pkg.verify_production(2, 4, 'VERIFIED');
    agri_ui_pkg.verify_production(2, 7, 'VERIFIED');
    agri_ui_pkg.verify_production(2, 2, 'REJECTED');
END;
/

PROMPT
PROMPT ############ PART 2 - ROLES AND ACCESS ############
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- T1 inactive user opens the menu (must be blocked)');
    agri_ui_pkg.menu(4);
    DBMS_OUTPUT.PUT_LINE('--- T2 inactive user tries a report (must be blocked)');
    agri_ui_pkg.report_top_crops(4);
    DBMS_OUTPUT.PUT_LINE('--- T3 data entry officer tries to verify a record (wrong role)');
    agri_ui_pkg.verify_production(3, 5, 'VERIFIED');
    DBMS_OUTPUT.PUT_LINE('--- T4 agricultural officer tries to create a user (wrong role)');
    agri_ui_pkg.create_user(2, 'new_guy', 'New Guy', 'DATA_ENTRY');
    DBMS_OUTPUT.PUT_LINE('--- T5 unknown user id');
    agri_ui_pkg.report_loss_rates(999);
    DBMS_OUTPUT.PUT_LINE('--- T6 admin is NOT allowed to enter production (separation of duties)');
    agri_ui_pkg.record_production(1, 1, 1, 'Maize', 2025, 'B', DATE '2025-03-01', DATE '2025-06-30', 100);
    DBMS_OUTPUT.PUT_LINE('--- T7 admin creates a user, then deactivates him; he is blocked at once');
    agri_ui_pkg.create_user(1, 'entry_temp', 'Temporary Clerk', 'DATA_ENTRY');
    agri_ui_pkg.set_user_status(1, 100, 'INACTIVE');
    agri_ui_pkg.register_farmer(100, '1199980099999999', 'Test Farmer', 'M', NULL, 'Huye');
    DBMS_OUTPUT.PUT_LINE('--- T8 admin tries to deactivate himself');
    agri_ui_pkg.set_user_status(1, 1, 'INACTIVE');
END;
/
PROMPT --- T9 trigger: the last active ADMIN cannot be deactivated even with direct SQL
BEGIN
    UPDATE system_users SET account_status = 'INACTIVE' WHERE user_id = 1;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[BLOCKED] ' || REGEXP_SUBSTR(SQLERRM, '^[^'||CHR(10)||']+'));
    ROLLBACK;
END;
/

PROMPT
PROMPT ############ PART 3 - BUSINESS RULES (each must stop with a clear message) ############
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- BR2 plot does not belong to the farmer');
    agri_ui_pkg.record_production(3, 2, 1, 'Maize', 2025, 'B', DATE '2025-03-01', DATE '2025-06-30', 500);
    DBMS_OUTPUT.PUT_LINE('--- BR2 farmer does not exist');
    agri_ui_pkg.record_production(3, 999, 1, 'Maize', 2025, 'B', DATE '2025-03-01', DATE '2025-06-30', 500);
    DBMS_OUTPUT.PUT_LINE('--- BR2 crop does not exist');
    agri_ui_pkg.record_production(3, 1, 1, 'Coffee', 2025, 'B', DATE '2025-03-01', DATE '2025-06-30', 500);
    DBMS_OUTPUT.PUT_LINE('--- BR3 harvest quantity must be positive');
    agri_ui_pkg.record_production(3, 1, 1, 'Maize', 2025, 'B', DATE '2025-03-01', DATE '2025-06-30', 0);
    DBMS_OUTPUT.PUT_LINE('--- BR3 plot area must be positive');
    agri_ui_pkg.register_plot(3, 1, 'MUS-001-X', -2);
    DBMS_OUTPUT.PUT_LINE('--- BR4 harvest before planting');
    agri_ui_pkg.record_production(3, 1, 1, 'Maize', 2025, 'B', DATE '2025-06-30', DATE '2025-03-01', 500);
    DBMS_OUTPUT.PUT_LINE('--- BR5 loss larger than the harvest (production 6 = 3300 kg)');
    agri_ui_pkg.record_loss(5, 6, 3500, 'Flood');
    DBMS_OUTPUT.PUT_LINE('--- BR6 sold + lost larger than the harvest (production 6: 2000 kg already sold)');
    agri_ui_pkg.record_sale(5, 6, 1500, 250);
    DBMS_OUTPUT.PUT_LINE('--- event date before the harvest date');
    agri_ui_pkg.record_sale(5, 6, 100, 250, DATE '2024-12-01');
    DBMS_OUTPUT.PUT_LINE('--- BR8 no events on a REJECTED record (production 2)');
    agri_ui_pkg.record_sale(3, 2, 10, 300);
    DBMS_OUTPUT.PUT_LINE('--- BR8 a VERIFIED record cannot be decided again');
    agri_ui_pkg.verify_production(2, 1, 'REJECTED');
    DBMS_OUTPUT.PUT_LINE('--- invalid national id / duplicate farmer');
    agri_ui_pkg.register_farmer(3, '12345', 'Bad Id', 'M', NULL, 'Huye');
    agri_ui_pkg.register_farmer(3, '1198070012345671', 'Uwimana Claudine', 'F', NULL, 'Musanze');
    DBMS_OUTPUT.PUT_LINE('--- unknown district');
    agri_ui_pkg.register_farmer(3, '1198070012345600', 'Somebody', 'F', NULL, 'Kampala');
END;
/
PROMPT --- trigger blocks a rule-breaking row even when typed directly in SQL (bypassing the package)
BEGIN
    INSERT INTO post_harvest_events (production_id, event_type, quantity_kg, loss_cause, event_date, recorded_by)
    VALUES (6, 'LOSS', 5000, 'typed directly', DATE '2025-03-10', 3);
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[BLOCKED] ' || REGEXP_SUBSTR(SQLERRM, '^[^'||CHR(10)||']+'));
    ROLLBACK;
END;
/

PROMPT
PROMPT ############ PART 4 - AUTOMATIC ACTIONS (triggers) ############
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- loss alert + FLAGGED status were created automatically for productions 3 and 5:');
    agri_ui_pkg.report_recorded_production(2);
    agri_ui_pkg.list_alerts(2, 'OPEN', 'LOSS_RATE');
END;
/
PROMPT --- officer reviews the first loss alert (trigger stamps reviewer and time)
DECLARE
    v_alert NUMBER;
BEGIN
    SELECT MIN(alert_id) INTO v_alert FROM alerts WHERE alert_type = 'LOSS_RATE';
    agri_ui_pkg.review_alert(2, v_alert, 'CLOSED', 'Visited farmer, advised hermetic bags and cold storage.');
    DBMS_OUTPUT.PUT_LINE('--- a CLOSED alert cannot be re-opened (trigger)');
    agri_ui_pkg.review_alert(2, v_alert, 'REVIEWED', 'reopen');
END;
/

PROMPT
PROMPT ############ PART 5 - HISTORY ############
EXEC agri_ui_pkg.audit_trail(1, 15);
EXEC agri_ui_pkg.audit_trail(2, 5);
PROMPT === 10_demo_data_and_tests.sql completed ===
