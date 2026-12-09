SET SERVEROUTPUT ON

DECLARE
    v_inv NUMBER;
    v_med NUMBER;
BEGIN
    SELECT i.inventory_id, i.medicine_id INTO v_inv, v_med
      FROM inventory i JOIN pharmacies p ON p.pharmacy_id = i.pharmacy_id
     WHERE i.batch_no = 'B3' AND p.pharmacy_name = 'Sample Pharmacy Kimironko';

    -- Temporary change: mark the medicine PROHIBITED
    UPDATE medicines SET dispensing_type = 'PROHIBITED', rw_category = 'VERY_SEVERE'
     WHERE medicine_id = v_med;

    BEGIN
        pkg_dispensing.dispense('staff1', v_inv, 1);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('BLOCKED: ' || SQLERRM);
    END;

    ROLLBACK;   -- undoes the temporary change
    DBMS_OUTPUT.PUT_LINE('Temporary change rolled back.');
END;
/

SELECT brand_name, dispensing_type FROM medicines WHERE brand_name = 'Tattoo numbing cream';
SELECT action, new_value FROM audit_history WHERE action = 'BLOCKED' ORDER BY audit_id DESC FETCH FIRST 1 ROWS ONLY;