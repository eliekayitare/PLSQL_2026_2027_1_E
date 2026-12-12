v
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 07: PREDICTION AND AI
-- File: 02_prediction_system_procedure.sql
--
-- Purpose:
-- Generate annual visitor demand forecast and warning.
--
-- Required permission:
-- REVIEW_PREDICTIONS
-- ============================================================

CREATE OR REPLACE PROCEDURE PR_GENERATE_DEMAND_WARNING
AS
    V_LATEST_YEAR NUMBER;
    V_LATEST_VISITORS NUMBER;

    V_INTERCEPT NUMBER;
    V_SLOPE NUMBER;

    V_FORECAST_YEAR NUMBER := 2027;
    V_PREDICTED_VISITORS NUMBER;

    V_VISITOR_DIFFERENCE NUMBER;
    V_CHANGE_PERCENTAGE NUMBER;

    V_DEMAND_WARNING VARCHAR2(100);

BEGIN
    -- 1. Check the logged-in user's permission.
    APP_AUTH_PKG.PR_REQUIRE_PERMISSION(
        'REVIEW_PREDICTIONS'
    );

    -- 2. Validate the historical dataset.
    PR_VALIDATE_PREDICTION_DATASET(
        P_DATASET_NAME => 'STG_VISITORS_NATIONALITY'
    );

    -- 3. Get the latest actual visitor record.
    SELECT
        YEAR_ID,
        TOTAL_VISITORS
    INTO
        V_LATEST_YEAR,
        V_LATEST_VISITORS
    FROM (
        SELECT
            YEAR_ID,
            TOTAL_VISITORS,
            ROW_NUMBER() OVER (
                ORDER BY YEAR_ID DESC
            ) AS RN
        FROM VISITOR_STATISTICS
        WHERE TOTAL_VISITORS IS NOT NULL
    )
    WHERE RN = 1;

    -- 4. Calculate Linear Regression model parameters.
    SELECT
        REGR_INTERCEPT(TOTAL_VISITORS, YEAR_ID),
        REGR_SLOPE(TOTAL_VISITORS, YEAR_ID)
    INTO
        V_INTERCEPT,
        V_SLOPE
    FROM VISITOR_STATISTICS
    WHERE TOTAL_VISITORS IS NOT NULL;

    -- 5. Ensure the forecast year is after the latest actual year.
    IF V_FORECAST_YEAR <= V_LATEST_YEAR THEN
        RAISE_APPLICATION_ERROR(
            -20071,
            'Forecast year must be after the latest actual year.'
        );
    END IF;

    -- 6. Generate the forecast.
    V_PREDICTED_VISITORS :=
        ROUND(
            V_INTERCEPT +
            V_SLOPE * V_FORECAST_YEAR
        );

    -- 7. Calculate the difference and percentage change.
    V_VISITOR_DIFFERENCE :=
        V_PREDICTED_VISITORS - V_LATEST_VISITORS;

    IF V_LATEST_VISITORS = 0 THEN
        V_CHANGE_PERCENTAGE := NULL;
    ELSE
        V_CHANGE_PERCENTAGE :=
            ROUND(
                V_VISITOR_DIFFERENCE /
                V_LATEST_VISITORS * 100,
                2
            );
    END IF;

    -- 8. Generate the demand warning.
    IF V_PREDICTED_VISITORS > V_LATEST_VISITORS THEN

        V_DEMAND_WARNING := 'DEMAND INCREASE WARNING';

    ELSIF V_PREDICTED_VISITORS < V_LATEST_VISITORS THEN

        V_DEMAND_WARNING :=
            'DEMAND DECLINE WARNING - REVIEW BUSINESS PLANS';

    ELSE

        V_DEMAND_WARNING :=
            'DEMAND EXPECTED TO REMAIN STABLE';

    END IF;

    -- 9. Display the prediction report.
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE(' VISITOR DEMAND PREDICTION REPORT');
    DBMS_OUTPUT.PUT_LINE('======================================');

    DBMS_OUTPUT.PUT_LINE(
        'Latest Actual Year: ' || V_LATEST_YEAR
    );

    DBMS_OUTPUT.PUT_LINE(
        'Latest Actual Visitors: ' || V_LATEST_VISITORS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Forecast Year: ' || V_FORECAST_YEAR
    );

    DBMS_OUTPUT.PUT_LINE(
        'Predicted Visitors: ' || V_PREDICTED_VISITORS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Visitor Difference: ' || V_VISITOR_DIFFERENCE
    );

    DBMS_OUTPUT.PUT_LINE(
        'Percentage Change: ' || V_CHANGE_PERCENTAGE || '%'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Demand Warning: ' || V_DEMAND_WARNING
    );

    DBMS_OUTPUT.PUT_LINE('======================================');

END PR_GENERATE_DEMAND_WARNING;
/