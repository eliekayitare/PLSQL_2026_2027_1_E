SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_pharm  NUMBER;  v_other NUMBER;
    v_otc    NUMBER;  v_low   NUMBER;  v_rx  NUMBER;  v_sa NUMBER;
    v_proh   NUMBER;  v_exp   NUMBER;
    v_med_rx NUMBER;  v_med_sa NUMBER;
    v_qty    NUMBER;

    PROCEDURE run_case (p_label IN VARCHAR2, p_user IN VARCHAR2, p_inv IN NUMBER,
                        p_qty IN NUMBER, p_rx IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- ' || p_label);
        pkg_dispensing.dispense(p_user, p_inv, p_qty, p_rx);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('BLOCKED: ' || SQLERRM);
    END run_case;
BEGIN
    SELECT pharmacy_id INTO v_pharm FROM pharmacies WHERE pharmacy_name = 'Sample Pharmacy Kimironko';

    -- Find suitable stock rows at the pharmacy of staff1 (Kimironko)
    SELECT MIN(i.inventory_id) INTO v_otc FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
     WHERE i.pharmacy_id = v_pharm AND m.dispensing_type = 'OTC'
       AND i.quantity_on_hand >= 5 AND i.expiry_date >= TRUNC(SYSDATE);
    SELECT MIN(i.inventory_id) INTO v_low FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
     WHERE i.pharmacy_id = v_pharm AND m.dispensing_type = 'OTC' AND i.inventory_id <> v_otc
       AND i.quantity_on_hand > i.min_level AND i.expiry_date >= TRUNC(SYSDATE);
    SELECT MIN(i.inventory_id) INTO v_rx FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
     WHERE i.pharmacy_id = v_pharm AND m.dispensing_type = 'PRESCRIPTION'
       AND i.quantity_on_hand >= 5 AND i.expiry_date >= TRUNC(SYSDATE);
    SELECT MIN(i.inventory_id) INTO v_sa FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
     WHERE i.pharmacy_id = v_pharm AND m.dispensing_type = 'SPECIAL_AUTH'
       AND i.quantity_on_hand >= 5 AND i.expiry_date >= TRUNC(SYSDATE);
    SELECT MIN(i.inventory_id) INTO v_proh FROM inventory i JOIN medicines m ON m.medicine_id = i.medicine_id
     WHERE i.pharmacy_id = v_pharm AND m.dispensing_type = 'PROHIBITED';
    SELECT MIN(inventory_id) INTO v_exp FROM inventory
     WHERE pharmacy_id = v_pharm AND expiry_date < TRUNC(SYSDATE) AND quantity_on_hand > 0;
    SELECT MIN(inventory_id) INTO v_other FROM inventory WHERE pharmacy_id <> v_pharm;

    SELECT medicine_id INTO v_med_rx FROM inventory WHERE inventory_id = v_rx;
    SELECT medicine_id INTO v_med_sa FROM inventory WHERE inventory_id = v_sa;

    -- Two test prescriptions (re-runnable)
    DELETE FROM prescriptions WHERE prescription_no LIKE 'RX-TEST-%';
    INSERT INTO prescriptions (prescription_no, medicine_id, patient_ref, prescriber_name, issued_date)
    VALUES ('RX-TEST-001', v_med_rx, 'PAT-001', 'Dr. Sample', TRUNC(SYSDATE));
    INSERT INTO prescriptions (prescription_no, medicine_id, patient_ref, prescriber_name, issued_date)
    VALUES ('RX-TEST-002', v_med_sa, 'PAT-002', 'Dr. Sample', TRUNC(SYSDATE));
    COMMIT;

    run_case('1  OTC medicine, active staff, enough stock (should work)', 'staff1', v_otc, 2);
    run_case('2  Prescription-only medicine, no prescription (should block)', 'staff1', v_rx, 1);
    run_case('3  Prescription-only medicine, valid prescription (should work)', 'staff1', v_rx, 1, 'RX-TEST-001');
    run_case('4  Same prescription used again (should block)', 'staff1', v_rx, 1, 'RX-TEST-001');
    run_case('5  Special-authorization medicine, valid prescription (should work)', 'staff1', v_sa, 1, 'RX-TEST-002');
    run_case('6  PROHIBITED medicine (should block)', 'staff1', v_proh, 1);
    run_case('7  Expired batch (should block)', 'staff1', v_exp, 1);
    run_case('8  Quantity above stock (should block)', 'staff1', v_otc, 100000);
    run_case('9  Patient tries to dispense (should block)', 'patient1', v_otc, 1);
    run_case('10 Inactive staff account (should block)', 'staff_old', v_otc, 1);
    run_case('11 Staff dispensing from another pharmacy (should block)', 'staff1', v_other, 1);
    run_case('12 Unknown user (should block)', 'nobody', v_otc, 1);

    -- 13: dispense down to the minimum level, so trigger 2 creates a reorder
    SELECT quantity_on_hand - min_level INTO v_qty FROM inventory WHERE inventory_id = v_low;
    run_case('13 Dispense down to the minimum level (reorder trigger should fire)', 'staff1', v_low, v_qty);
END;
/

SELECT movement_id, movement_type, quantity, SUBSTR(note, 1, 60) AS note FROM stock_movements ORDER BY movement_id;
SELECT action, COUNT(*) AS how_many FROM audit_history GROUP BY action;
SELECT status, reason FROM reorders ORDER BY reorder_id;
SELECT prescription_no, status FROM prescriptions WHERE prescription_no LIKE 'RX-TEST-%';