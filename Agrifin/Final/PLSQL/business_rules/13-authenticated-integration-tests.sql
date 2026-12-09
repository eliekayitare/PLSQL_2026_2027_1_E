-- Run only in a development schema, as a standalone script with no unrelated
-- uncommitted work. Temporary setup and test records are committed and removed
-- by this script. Autonomous immutable audit records remain as test evidence.
-- The test account uses a non-login marker; the session is registered directly
-- through AGRIFIN_AUTH_PKG and is not suitable for application authentication.

SET SERVEROUTPUT ON

DECLARE
    l_suffix             VARCHAR2(12);
    l_test_username      app_users.username%TYPE;
    l_app_user_id        app_users.app_user_id%TYPE;
    l_role_id            app_roles.role_id%TYPE;
    l_active_farmer_id   farmers.farmer_id%TYPE;
    l_inactive_farmer_id farmers.farmer_id%TYPE;
    l_commodity_id       commodities.commodity_id%TYPE;
    l_session_hash       RAW(32);
    l_season_1_code      harvest_seasons.season_code%TYPE;
    l_season_2_code      harvest_seasons.season_code%TYPE;
    l_season_1_start     harvest_seasons.season_start_date%TYPE;
    l_season_2_start     harvest_seasons.season_start_date%TYPE;
    l_harvest_1_id       harvests.harvest_id%TYPE;
    l_harvest_2_id       harvests.harvest_id%TYPE;
    l_loan_id            loans.loan_id%TYPE;
    l_unexpected_id      NUMBER;
    l_max_loan           NUMBER;
    l_audit_count        PLS_INTEGER;
    l_audit_id           transaction_audit.audit_id%TYPE;
    l_error              VARCHAR2(1000);

    PROCEDURE expect_error(
        p_expected_code IN NUMBER,
        p_test_name     IN VARCHAR2,
        p_test_case     IN PLS_INTEGER
    ) IS
    BEGIN
        CASE p_test_case
            WHEN 1 THEN
                agrifin_utils_pkg.create_harvest(
                    l_active_farmer_id,
                    l_commodity_id,
                    l_season_1_code,
                    l_season_1_start + 20,
                    10,
                    79.99,
                    100,
                    l_unexpected_id
                );
            WHEN 2 THEN
                agrifin_utils_pkg.create_harvest(
                    l_active_farmer_id,
                    l_commodity_id,
                    l_season_1_code,
                    l_season_1_start + 21,
                    10,
                    100,
                    NULL,
                    l_unexpected_id
                );
            WHEN 3 THEN
                agrifin_utils_pkg.apply_for_loan(
                    l_active_farmer_id,
                    l_max_loan + 0.01,
                    15,
                    l_unexpected_id
                );
            WHEN 4 THEN
                agrifin_utils_pkg.apply_for_loan(
                    l_active_farmer_id,
                    500,
                    15.01,
                    l_unexpected_id
                );
            WHEN 5 THEN
                agrifin_utils_pkg.apply_for_loan(
                    l_inactive_farmer_id,
                    1,
                    5,
                    l_unexpected_id
                );
            WHEN 6 THEN
                agrifin_utils_pkg.apply_for_loan(
                    l_active_farmer_id,
                    1,
                    5,
                    l_unexpected_id
                );
            WHEN 7 THEN
                UPDATE transaction_audit
                SET changed_by = 'INTEGRATION_TEST_TAMPER'
                WHERE audit_id = l_audit_id;
            WHEN 8 THEN
                DELETE FROM transaction_audit
                WHERE audit_id = l_audit_id;
        END CASE;

        RAISE_APPLICATION_ERROR(
            -20998,
            'Expected error was not raised for test: ' || p_test_name
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> p_expected_code THEN
                RAISE;
            END IF;
    END expect_error;

    PROCEDURE cleanup_test_data IS
    BEGIN
        IF l_loan_id IS NOT NULL THEN
            DELETE FROM loans WHERE loan_id = l_loan_id;
        END IF;

        IF l_harvest_1_id IS NOT NULL THEN
            DELETE FROM harvests WHERE harvest_id = l_harvest_1_id;
        END IF;

        IF l_harvest_2_id IS NOT NULL THEN
            DELETE FROM harvests WHERE harvest_id = l_harvest_2_id;
        END IF;

        DELETE FROM harvest_seasons
        WHERE season_code IN (l_season_1_code, l_season_2_code);

        DELETE FROM app_sessions
        WHERE app_user_id = l_app_user_id;

        agrifin_auth_pkg.clear_current_session;

        DELETE FROM app_user_roles
        WHERE app_user_id = l_app_user_id;

        DELETE FROM app_users
        WHERE app_user_id = l_app_user_id;

        IF l_active_farmer_id IS NOT NULL THEN
            DELETE FROM farmers WHERE farmer_id = l_active_farmer_id;
        END IF;

        IF l_inactive_farmer_id IS NOT NULL THEN
            DELETE FROM farmers WHERE farmer_id = l_inactive_farmer_id;
        END IF;
    END cleanup_test_data;
BEGIN
    agrifin_auth_pkg.clear_current_session;

    l_suffix := SUBSTR(RAWTOHEX(SYS_GUID()), 1, 12);
    l_test_username := 'AGRIFIN_ITEST_' || l_suffix;
    l_season_1_code := 'IT-' || l_suffix || '-1';
    l_season_2_code := 'IT-' || l_suffix || '-2';

    SELECT MIN(commodity_id)
    INTO l_commodity_id
    FROM commodities;

    IF l_commodity_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20998,
            'Integration test requires at least one COMMODITIES row.'
        );
    END IF;

    SELECT role_id
    INTO l_role_id
    FROM app_roles
    WHERE role_name = 'FARMER';

    SELECT NVL(MAX(season_start_date), TRUNC(SYSDATE)) + 1
    INTO l_season_1_start
    FROM harvest_seasons;
    l_season_2_start := l_season_1_start + 90;

    INSERT INTO farmers (name, status)
    VALUES ('AGRIFIN IT ACTIVE ' || l_suffix, 'ACTIVE')
    RETURNING farmer_id INTO l_active_farmer_id;

    INSERT INTO farmers (name, status)
    VALUES ('AGRIFIN IT INACTIVE ' || l_suffix, 'INACTIVE')
    RETURNING farmer_id INTO l_inactive_farmer_id;

    INSERT INTO harvest_seasons (
        season_code, season_start_date, season_end_date
    )
    VALUES (
        l_season_1_code, l_season_1_start, l_season_1_start + 89
    );

    INSERT INTO harvest_seasons (
        season_code, season_start_date, season_end_date
    )
    VALUES (
        l_season_2_code, l_season_2_start, l_season_2_start + 89
    );

    INSERT INTO app_users (username, password_hash, farmer_id)
    VALUES (
        l_test_username,
        'INTEGRATION_TEST_NO_LOGIN',
        l_active_farmer_id
    )
    RETURNING app_user_id INTO l_app_user_id;

    INSERT INTO app_user_roles (app_user_id, role_id)
    VALUES (l_app_user_id, l_role_id);

    SELECT STANDARD_HASH(
        RAWTOHEX(SYS_GUID()) ||
            TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF9TZH:TZM'),
        'SHA256'
    )
    INTO l_session_hash
    FROM dual;

    agrifin_auth_pkg.register_session(
        l_test_username,
        l_session_hash,
        SYSTIMESTAMP + INTERVAL '15' MINUTE
    );

    COMMIT;
    agrifin_auth_pkg.set_current_session(l_session_hash);

    agrifin_utils_pkg.create_harvest(
        l_active_farmer_id,
        l_commodity_id,
        l_season_1_code,
        l_season_1_start + 10,
        10,
        80,
        100,
        l_harvest_1_id
    );

    agrifin_utils_pkg.create_harvest(
        l_active_farmer_id,
        l_commodity_id,
        l_season_2_code,
        l_season_2_start + 10,
        10,
        120,
        100,
        l_harvest_2_id
    );

    l_max_loan := agrifin_utils_pkg.fn_calc_max_loan(l_active_farmer_id);
    IF l_max_loan <> 1000 THEN
        RAISE_APPLICATION_ERROR(
            -20998,
            'Expected the test farmer loan cap to be 1000 RWF; got ' ||
                TO_CHAR(l_max_loan)
        );
    END IF;

    agrifin_utils_pkg.apply_for_loan(
        l_active_farmer_id,
        l_max_loan,
        15,
        l_loan_id
    );

    expect_error(-20003, 'harvest price below 80 percent', 1);
    expect_error(-20004, 'harvest benchmark missing', 2);
    expect_error(-20005, 'loan exceeds calculated cap', 3);
    expect_error(-20007, 'interest rate exceeds 15 percent', 4);

    UPDATE app_users
    SET farmer_id = l_inactive_farmer_id
    WHERE app_user_id = l_app_user_id;
    expect_error(-20001, 'inactive farmer cannot apply', 5);
    UPDATE app_users
    SET farmer_id = l_active_farmer_id
    WHERE app_user_id = l_app_user_id;

    UPDATE harvests
    SET listing_price = NULL,
        wfp_benchmark_price = NULL
    WHERE harvest_id = l_harvest_1_id;
    expect_error(-20006, 'both recent seasons need benchmarked harvests', 6);
    UPDATE harvests
    SET listing_price = 80,
        wfp_benchmark_price = 100
    WHERE harvest_id = l_harvest_1_id;

    SELECT COUNT(*)
    INTO l_audit_count
    FROM transaction_audit
    WHERE changed_by = l_test_username
      AND table_name IN ('HARVESTS', 'LOANS')
      AND action IN ('INSERT', 'UPDATE', 'DELETE');

    IF l_audit_count < 8 THEN
        RAISE_APPLICATION_ERROR(
            -20998,
            'Expected harvest and loan audit rows were not recorded.'
        );
    END IF;

    SELECT MIN(audit_id)
    INTO l_audit_id
    FROM transaction_audit
    WHERE changed_by = l_test_username
      AND table_name = 'HARVESTS'
      AND action = 'INSERT';

    IF l_audit_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20998,
            'No harvest audit record was available for immutability tests.'
        );
    END IF;

    expect_error(-20009, 'audit update is rejected', 7);
    expect_error(-20009, 'audit delete is rejected', 8);

    COMMIT;
    cleanup_test_data;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Authenticated integration tests passed. Audit evidence remains for ' ||
            l_test_username || '.'
    );
EXCEPTION
    WHEN OTHERS THEN
        l_error := SUBSTR(SQLERRM, 1, 1000);
        ROLLBACK;
        cleanup_test_data;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE(
            'Integration tests failed; temporary test rows were cleaned. ' ||
                l_error
        );
        RAISE;
END;
/
