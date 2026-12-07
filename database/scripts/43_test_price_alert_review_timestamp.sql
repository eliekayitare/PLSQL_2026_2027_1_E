
/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Test automatic price alert review timestamps
*/

SET SERVEROUTPUT ON;

DECLARE
    v_country_id       NUMBER;
    v_category_id      NUMBER;
    v_commodity_id     NUMBER;
    v_unit_id          NUMBER;
    v_market_id        NUMBER;
    v_currency_code    VARCHAR2(3);
    v_user_id          NUMBER;
    v_model_run_id     NUMBER;
    v_prediction_id    NUMBER;
    v_alert_id         NUMBER;
    v_alert2_id        NUMBER;

    v_created_at       TIMESTAMP;
    v_reviewed_at      TIMESTAMP;
    v_first_reviewed   TIMESTAMP;
BEGIN
    -- Find the existing active test user.
    SELECT user_id
    INTO v_user_id
    FROM app_users
    WHERE username = 'test_active'
      AND is_active = 'Y';

    -- Create temporary reference records.
    INSERT INTO countries (country_iso3, country_name)
    VALUES ('TST', 'Trigger Test Country')
    RETURNING country_id INTO v_country_id;

    INSERT INTO commodity_categories (category_name)
    VALUES ('Trigger Test Category')
    RETURNING category_id INTO v_category_id;

    INSERT INTO commodities (
        category_id, wfp_commodity_id, commodity_name
    )
    VALUES (
        v_category_id, 999999999, 'Trigger Test Commodity'
    )
    RETURNING commodity_id INTO v_commodity_id;

    INSERT INTO units (unit_code, description)
    VALUES ('TEST_UNIT', 'Temporary trigger test unit')
    RETURNING unit_id INTO v_unit_id;

    v_currency_code := 'TST';

    INSERT INTO currencies (currency_code, currency_name)
    VALUES (v_currency_code, 'Trigger Test Currency');

    INSERT INTO markets (
        country_id, admin_area_id, wfp_market_id, market_name
    )
    VALUES (
        v_country_id, NULL, 999999999, 'Trigger Test Market'
    )
    RETURNING market_id INTO v_market_id;

    -- Create a temporary model run.
    INSERT INTO model_runs (
        market_id,
        commodity_id,
        unit_id,
        currency_code,
        price_flag,
        price_type,
        model_name,
        algorithm_name,
        training_start_date,
        training_end_date,
        forecast_horizon_months,
        status,
        executed_by
    )
    VALUES (
        v_market_id,
        v_commodity_id,
        v_unit_id,
        v_currency_code,
        'actual',
        'Retail',
        'Trigger Test Model',
        'Test Algorithm',
        DATE '2023-01-01',
        DATE '2025-12-31',
        1,
        'PLANNED',
        v_user_id
    )
    RETURNING model_run_id INTO v_model_run_id;

    -- Create a temporary prediction.
    INSERT INTO price_predictions (
        model_run_id,
        forecast_date,
        predicted_price
    )
    VALUES (
        v_model_run_id,
        DATE '2030-01-01',
        100
    )
    RETURNING prediction_id INTO v_prediction_id;

    -- TEST 1: New OPEN alert must have no review timestamp.
    INSERT INTO price_alerts (
        prediction_id,
        alert_type,
        severity,
        alert_message,
        status
    )
    VALUES (
        v_prediction_id,
        'TRIGGER_TEST',
        'LOW',
        'Testing review timestamp automation',
        'OPEN'
    )
    RETURNING alert_id INTO v_alert_id;

    SELECT created_at, reviewed_at
    INTO v_created_at, v_reviewed_at
    FROM price_alerts
    WHERE alert_id = v_alert_id;

    IF v_reviewed_at IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Test 1 failed: OPEN alert has a review timestamp.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS 1: New OPEN alert has no review timestamp.'
    );

    -- TEST 2: OPEN -> ACKNOWLEDGED must set the timestamp.
    UPDATE price_alerts
    SET status = 'ACKNOWLEDGED'
    WHERE alert_id = v_alert_id;

    SELECT reviewed_at
    INTO v_reviewed_at
    FROM price_alerts
    WHERE alert_id = v_alert_id;

    IF v_reviewed_at IS NULL OR v_reviewed_at < v_created_at THEN
        RAISE_APPLICATION_ERROR(-20002,
            'Test 2 failed: Review timestamp was not assigned correctly.');
    END IF;

    v_first_reviewed := v_reviewed_at;

    DBMS_OUTPUT.PUT_LINE(
        'PASS 2: ACKNOWLEDGED status automatically sets review timestamp.'
    );

    -- TEST 3: ACKNOWLEDGED -> RESOLVED must preserve the timestamp.
    UPDATE price_alerts
    SET status = 'RESOLVED'
    WHERE alert_id = v_alert_id;

    SELECT reviewed_at
    INTO v_reviewed_at
    FROM price_alerts
    WHERE alert_id = v_alert_id;

    IF v_reviewed_at <> v_first_reviewed THEN
        RAISE_APPLICATION_ERROR(-20003,
            'Test 3 failed: Original review timestamp was not preserved.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS 3: RESOLVED status preserves the original review timestamp.'
    );

    -- TEST 4: Returning to OPEN must clear the timestamp.
    UPDATE price_alerts
    SET status = 'OPEN'
    WHERE alert_id = v_alert_id;

    SELECT reviewed_at
    INTO v_reviewed_at
    FROM price_alerts
    WHERE alert_id = v_alert_id;

    IF v_reviewed_at IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20004,
            'Test 4 failed: Returning to OPEN did not clear the timestamp.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS 4: Returning to OPEN clears the review timestamp.'
    );

    -- TEST 5: Inserting an already ACKNOWLEDGED alert sets its timestamp.
    INSERT INTO price_alerts (
        prediction_id,
        alert_type,
        severity,
        alert_message,
        status
    )
    VALUES (
        v_prediction_id,
        'TRIGGER_TEST',
        'MEDIUM',
        'Testing acknowledged alert insertion',
        'ACKNOWLEDGED'
    )
    RETURNING alert_id INTO v_alert2_id;

    SELECT created_at, reviewed_at
    INTO v_created_at, v_reviewed_at
    FROM price_alerts
    WHERE alert_id = v_alert2_id;

    IF v_reviewed_at IS NULL OR v_reviewed_at < v_created_at THEN
        RAISE_APPLICATION_ERROR(-20005,
            'Test 5 failed: ACKNOWLEDGED insert timestamp is incorrect.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS 5: Newly inserted ACKNOWLEDGED alert receives a timestamp.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL FIVE TRIGGER TESTS PASSED.'
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'ROLLBACK COMPLETE: All temporary test records were removed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);
        RAISE;
END;
/
