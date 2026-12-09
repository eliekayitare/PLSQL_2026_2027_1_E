SET SERVEROUTPUT ON
DECLARE
    v_circuit circuits.circuit_id%TYPE;
    v_before  NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_before FROM audit_log;
    DBMS_OUTPUT.PUT_LINE('audit rows before: ' || v_before);

    pkg_security.check_access('fia_director', 'APPROVE_CERT');

    SELECT MIN(circuit_id) INTO v_circuit FROM circuits;

    UPDATE circuits SET certification_status = 'SUSPENDED' WHERE circuit_id = v_circuit;
    UPDATE seasons SET is_locked = 'Y' WHERE season_year = 1990;
    UPDATE app_users SET account_status = 'INACTIVE' WHERE username = 'insp_anna';

    FOR r IN (SELECT table_name, record_key, action_type, old_value, new_value, changed_by
              FROM audit_log
              ORDER BY audit_id) LOOP
        DBMS_OUTPUT.PUT_LINE(r.table_name || ' | key=' || r.record_key || ' | ' || r.action_type ||
                             ' | ' || r.old_value || ' -> ' || r.new_value || ' | by ' || r.changed_by);
    END LOOP;

    ROLLBACK;
    DBMS_SESSION.CLEAR_IDENTIFIER;

    SELECT COUNT(*) INTO v_before FROM audit_log;
    DBMS_OUTPUT.PUT_LINE('audit rows after rollback: ' || v_before);
END;
/
