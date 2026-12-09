SET SERVEROUTPUT ON
DECLARE
    v_circ   NUMBER;
    v_res    NUMBER;
    v_rrace  NUMBER;
    v_fdrv   NUMBER;
    v_frace  NUMBER;
    v_risk   VARCHAR2(10);
    v_cnt    NUMBER;

    PROCEDURE rep (p_label IN VARCHAR2, p_msg IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 46) || p_msg);
    END rep;
BEGIN
    SELECT MIN(circuit_id) INTO v_circ FROM circuits;

    SELECT result_id, race_id INTO v_res, v_rrace
    FROM race_results
    WHERE race_id = (SELECT MIN(race_id) FROM races WHERE season_year = 1990)
      AND ROWNUM = 1;

    SELECT race_id, driver_id INTO v_frace, v_fdrv
    FROM race_results
    WHERE constructor_id = (SELECT constructor_id FROM constructors WHERE constructor_ref = 'ferrari')
      AND ROWNUM = 1;

    BEGIN
        pkg_ops.approve_circuit('insp_anna', v_circ);
        rep('1 inspector approves certification', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('1 inspector approves certification', SQLERRM);
    END;

    BEGIN
        pkg_ops.approve_circuit('fia_director', v_circ);
        rep('2 admin approves certification', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('2 admin approves certification', SQLERRM);
    END;

    BEGIN
        pkg_ops.suspend_circuit('fia_director', v_circ, NULL);
        rep('3 suspend without reason', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('3 suspend without reason', SQLERRM);
    END;

    BEGIN
        pkg_ops.suspend_circuit('fia_director', v_circ, 'Barrier failure found at turn 4');
        rep('4 suspend with reason', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('4 suspend with reason', SQLERRM);
    END;

    BEGIN
        pkg_ops.log_inspection('insp_anna', v_circ, 'HIGH', 'Run-off area too short');
        SELECT risk_status INTO v_risk FROM circuits WHERE circuit_id = v_circ;
        rep('5 HIGH inspection report', 'ACCEPTED, circuit risk_status now ' || v_risk);
    EXCEPTION WHEN OTHERS THEN rep('5 HIGH inspection report', SQLERRM);
    END;

    BEGIN
        pkg_ops.report_breakdown('team_ferrari', v_frace, v_fdrv, 'ENGINE', 'HIGH', 'Engine failure on lap 10');
        rep('6 Ferrari reports own driver breakdown', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('6 Ferrari reports own driver breakdown', SQLERRM);
    END;

    BEGIN
        pkg_ops.report_breakdown('team_mclaren', v_frace, v_fdrv, 'ENGINE', 'HIGH', 'Not our driver');
        rep('7 McLaren reports a Ferrari driver', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('7 McLaren reports a Ferrari driver', SQLERRM);
    END;

    BEGIN
        pkg_ops.set_season_lock('fia_director', 1990, 'Y');
        rep('8 admin locks season 1990', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('8 admin locks season 1990', SQLERRM);
    END;

    BEGIN
        UPDATE race_results SET position_order = position_order WHERE result_id = v_res;
        rep('9 direct change in locked season', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('9 direct change in locked season', SQLERRM);
    END;

    BEGIN
        pkg_ops.override_result_status('fia_director', v_res, 1, 'short');
        rep('10 override with short note', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('10 override with short note', SQLERRM);
    END;

    BEGIN
        pkg_ops.override_result_status('fia_director', v_res, 1, 'Corrected status after steward review');
        rep('11 override with full note', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('11 override with full note', SQLERRM);
    END;

    BEGIN
        pkg_ops.set_user_status('fia_director', 'insp_paul', 'ACTIVE');
        rep('12 admin reactivates insp_paul', 'ACCEPTED');
    EXCEPTION WHEN OTHERS THEN rep('12 admin reactivates insp_paul', SQLERRM);
    END;

    SELECT COUNT(*) INTO v_cnt FROM audit_log WHERE action_type = 'OVERRIDE';
    rep('OVERRIDE rows in audit_log', v_cnt);

    ROLLBACK;
    pkg_ops.g_override := FALSE;
    DBMS_SESSION.CLEAR_IDENTIFIER;

    SELECT COUNT(*) INTO v_cnt FROM audit_log;
    rep('audit rows after rollback', v_cnt);
END;
/
