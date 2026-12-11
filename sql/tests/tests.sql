
-- One test per rule and trigger. Each prints PASS or FAIL.
-- Everything is rolled back at the end: the tests leave


SET SERVEROUTPUT ON
DECLARE
    v_admin    NUMBER;
    v_officer  NUMBER;
    v_farmer   NUMBER;
    v_farmer2  NUMBER;
    v_crop     NUMBER;
    v_district NUMBER;
    v_record   NUMBER;
    v_estimate NUMBER;
    v_count    NUMBER;
    v_alert    NUMBER;
    v_id       NUMBER;

    e_protected EXCEPTION;                   -- from trg_protect_survey
    PRAGMA EXCEPTION_INIT(e_protected, -20011);

    PROCEDURE show(p_test IN VARCHAR2, p_ok IN BOOLEAN) IS
    BEGIN
        IF p_ok THEN
            DBMS_OUTPUT.PUT_LINE('PASS  ' || p_test);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_test);
        END IF;
    END show;
BEGIN
    DBMS_SESSION.SET_IDENTIFIER('test_script');   -- "who" in the history
    SELECT user_id INTO v_admin   FROM app_users WHERE username = 'admin';
    SELECT user_id INTO v_officer FROM app_users WHERE username = 'officer1';
    SELECT user_id INTO v_farmer  FROM app_users WHERE username = 'farmer1';
    SELECT user_id INTO v_farmer2 FROM app_users WHERE username = 'farmer2';
    SELECT crop_id INTO v_crop FROM crops WHERE crop_name = 'Maize';
    SELECT district_id INTO v_district FROM districts WHERE district_name = 'Gasabo';

    -- T1-T3: a good harvest is saved, estimated and logged
    pkg_records.add_harvest(v_farmer, v_district, v_crop, 901, 1000, 500, 10,
                            v_record, v_estimate);
    show('T1 farmer adds a harvest', v_record IS NOT NULL);
    show('T2 the system estimated the loss', v_estimate IS NOT NULL);
    SELECT COUNT(*) INTO v_count FROM audit_log
    WHERE  table_name = 'HARVEST_RECORDS' AND record_id = v_record
    AND    changed_by = 'test_script';
    show('T3 trigger wrote the history with the app user', v_count = 1);

    -- T4: R5 the same plot and crop twice
    BEGIN
        pkg_records.add_harvest(v_farmer, v_district, v_crop, 901, 1000, 500, 10,
                                v_id, v_estimate);
        show('T4 duplicate refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_duplicate THEN show('T4 duplicate refused (ORA-20005)', TRUE);
    END;

    -- T5: R3 negative harvest
    BEGIN
        pkg_records.add_harvest(v_farmer, v_district, v_crop, 902, 1000, -5, NULL,
                                v_id, v_estimate);
        show('T5 negative quantity refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_bad_quantity THEN
            show('T5 negative quantity refused (ORA-20003)', TRUE);
    END;

    -- T6: R6 loss bigger than the harvest
    BEGIN
        pkg_records.add_harvest(v_farmer, v_district, v_crop, 903, 1000, 100, 150,
                                v_id, v_estimate);
        show('T6 loss above harvest refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_loss_above_harvest THEN
            show('T6 loss above harvest refused (ORA-20006)', TRUE);
    END;

    -- T7: R7 plot area 0
    BEGIN
        pkg_records.add_harvest(v_farmer, v_district, v_crop, 904, 0, 100, NULL,
                                v_id, v_estimate);
        show('T7 area 0 refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_bad_area THEN show('T7 area 0 refused (ORA-20008)', TRUE);
    END;

    -- T8: R4 district missing
    BEGIN
        pkg_records.add_harvest(v_farmer, NULL, v_crop, 905, 500, 100, NULL,
                                v_id, v_estimate);
        show('T8 missing district refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_missing_value THEN
            show('T8 missing district refused (ORA-20004)', TRUE);
    END;

    -- T9: R2 an officer may not add a harvest
    BEGIN
        pkg_records.add_harvest(v_officer, v_district, v_crop, 906, 500, 100, NULL,
                                v_id, v_estimate);
        show('T9 wrong role refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_no_permission THEN show('T9 wrong role refused (ORA-20002)', TRUE);
    END;

    -- T10: R8 a high loss (30%) creates an alert (trigger)
    pkg_records.add_harvest(v_farmer, v_district, v_crop, 907, 500, 100, 30,
                            v_id, v_estimate);
    SELECT MAX(alert_id) INTO v_alert FROM loss_alerts WHERE record_id = v_id;
    show('T10 trigger created a loss alert', v_alert IS NOT NULL);

    -- T11: an officer closes it, and the decision is logged
    pkg_records.close_alert(v_officer, v_alert);
    SELECT COUNT(*) INTO v_count FROM audit_log
    WHERE  action = 'CLOSE' AND record_id = v_alert;
    show('T11 closing the alert is in the history', v_count = 1);

    -- T12: R1 an inactive user is stopped
    pkg_users.set_status(v_admin, v_farmer2, 'INACTIVE');
    BEGIN
        pkg_records.add_harvest(v_farmer2, v_district, v_crop, 908, 500, 100, NULL,
                                v_id, v_estimate);
        show('T12 inactive user refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_inactive_user THEN
            show('T12 inactive user refused (ORA-20001)', TRUE);
    END;

    -- T13: a wrong password is refused
    BEGIN
        v_id := pkg_users.login('farmer1', 'wrong-password');
        show('T13 wrong password refused', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_login_failed THEN
            show('T13 wrong password refused (ORA-20009)', TRUE);
    END;

    -- T14: survey rows cannot be changed (trigger)
    BEGIN
        UPDATE harvest_records SET plot_no = plot_no WHERE source_row_id = 1;
        show('T14 survey row protected', FALSE);
    EXCEPTION
        WHEN e_protected THEN show('T14 survey row protected (ORA-20011)', TRUE);
    END;

    -- T15-T17: rule 9 advice notes
    pkg_records.add_note(v_officer, v_record, 'Dry the maize well before storage.', v_id);
    show('T15 officer adds an advice note', v_id IS NOT NULL);

    SELECT COUNT(*) INTO v_count FROM audit_log
    WHERE  table_name = 'ADVISORY_NOTES' AND record_id = v_id
    AND    changed_by = 'test_script';
    show('T16 trigger wrote the advice to the history', v_count = 1);

    BEGIN
        pkg_records.add_note(v_farmer, v_record, 'A farmer tries to add advice.', v_id);
        show('T17 farmer cannot add advice', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_no_permission THEN
            show('T17 farmer cannot add advice (ORA-20002)', TRUE);
    END;

    -- T18-T19: only the admin manages reference data
    pkg_records.add_crop(v_admin, 'Test crop', 1, v_id);
    show('T18 admin adds a crop', v_id IS NOT NULL);
    BEGIN
        pkg_records.add_crop(v_officer, 'Another crop', 1, v_id);
        show('T19 officer cannot add a crop', FALSE);
    EXCEPTION
        WHEN pkg_rules.e_no_permission THEN
            show('T19 officer cannot add a crop (ORA-20002)', TRUE);
    END;

    DBMS_SESSION.CLEAR_IDENTIFIER;
    ROLLBACK;                                 -- leave nothing behind
    DBMS_OUTPUT.PUT_LINE('Done. All test changes were rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('FAIL  unexpected error: ' || SQLERRM);
        DBMS_SESSION.CLEAR_IDENTIFIER;
        ROLLBACK;
END;
/
