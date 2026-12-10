CREATE OR REPLACE PACKAGE afritour_core_pkg AS

    e_user_not_found EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_not_found, -20001);

    e_user_inactive EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_inactive, -20002);

    e_unauthorized_role EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unauthorized_role, -20003);

    e_invalid_rule_value EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_rule_value, -20004);

    -- Reports
    PROCEDURE view_least_visited_countries(
        p_caller_id IN users.user_id%TYPE,
        p_top_n IN NUMBER DEFAULT 10
    );

    PROCEDURE view_promotion_strategies(
        p_caller_id IN users.user_id%TYPE,
        p_focus_area IN VARCHAR2 DEFAULT 'ALL'
    );

    PROCEDURE view_country_forecast(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN countries.country_id%TYPE
    );

    PROCEDURE view_rejected_records_report(
        p_caller_id IN users.user_id%TYPE,
        p_sample_n IN NUMBER DEFAULT 5
    );

    PROCEDURE view_audit_log(
        p_caller_id IN users.user_id%TYPE,
        p_limit IN NUMBER DEFAULT 15
    );

    -- Administration
    PROCEDURE update_alert_threshold(
        p_caller_id IN users.user_id%TYPE,
        p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
        p_new_growth IN alert_thresholds.min_growth_pct%TYPE
    );

    PROCEDURE toggle_user_status(
        p_caller_id IN users.user_id%TYPE,
        p_target_user IN users.user_id%TYPE,
        p_new_status IN users.is_active%TYPE
    );

    PROCEDURE generate_tourism_forecasts(
        p_caller_id IN users.user_id%TYPE,
        p_target_year IN NUMBER DEFAULT 2025
    );

    -- Legacy attraction entry: Admin only
    PROCEDURE add_attraction_asset(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN attractions.country_id%TYPE,
        p_category_id IN attractions.category_id%TYPE,
        p_attraction_name IN attractions.attraction_name%TYPE,
        p_is_unesco IN attractions.is_unesco%TYPE,
        p_rating IN attractions.visitor_rating%TYPE
    );

    -- Legacy policy approval
    PROCEDURE add_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN promotion_strategies.country_id%TYPE,
        p_focus_area IN promotion_strategies.focus_area%TYPE,
        p_action_plan IN promotion_strategies.recommended_action%TYPE
    );

    PROCEDURE approve_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_strategy_id IN promotion_strategies.strategy_id%TYPE
    );

    -- Officer submissions
    PROCEDURE submit_attraction(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN attractions.country_id%TYPE,
        p_category_id IN attractions.category_id%TYPE,
        p_attraction_name IN attractions.attraction_name%TYPE,
        p_is_unesco IN attractions.is_unesco%TYPE,
        p_rating IN attractions.visitor_rating%TYPE,
        p_annual_site_visitors IN attractions.annual_site_visitors%TYPE
    );

    PROCEDURE submit_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN promotion_strategies.country_id%TYPE,
        p_alert_id IN promotion_strategies.alert_id%TYPE,
        p_focus_area IN promotion_strategies.focus_area%TYPE,
        p_action_plan IN promotion_strategies.recommended_action%TYPE
    );

    PROCEDURE submit_threshold_change(
        p_caller_id IN users.user_id%TYPE,
        p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
        p_new_growth IN alert_thresholds.min_growth_pct%TYPE
    );

    -- Admin approvals
    PROCEDURE approve_attraction_submission(
        p_admin_id IN users.user_id%TYPE,
        p_submission_id IN attraction_submissions.submission_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE approve_policy_submission(
        p_admin_id IN users.user_id%TYPE,
        p_submission_id IN policy_submissions.submission_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE approve_threshold_change(
        p_admin_id IN users.user_id%TYPE,
        p_request_id IN threshold_change_requests.request_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    );

END afritour_core_pkg;
/

CREATE OR REPLACE PACKAGE BODY afritour_core_pkg AS

    ----------------------------------------------------------------------
    -- PROCEDURE write_audit_log

    ----------------------------------------------------------------------  
    PROCEDURE write_audit_log(
    p_table_name IN VARCHAR2,
    p_action_type IN VARCHAR2,
    p_record_id IN VARCHAR2,
    p_user_id IN users.user_id%TYPE,
    p_old_value IN CLOB DEFAULT NULL,
    p_new_value IN CLOB DEFAULT NULL
) IS
    v_username users.username%TYPE;
BEGIN
    SELECT username
    INTO v_username
    FROM users
    WHERE user_id = p_user_id;

    INSERT INTO audit_log (
        table_name,
        action_type,
        record_id,
        changed_by,
        change_timestamp,
        old_value,
        new_value
    )
    VALUES (
        p_table_name,
        p_action_type,
        p_record_id,
        v_username,
        SYSTIMESTAMP,
        p_old_value,
        p_new_value
    );
END write_audit_log;

    ------------------------------------------------------------------
    -- PRIVATE SECURITY CHECK
    ------------------------------------------------------------------
    PROCEDURE verify_user_access(
        p_caller_id IN users.user_id%TYPE,
        p_allowed_roles IN VARCHAR2
    ) IS
        v_is_active users.is_active%TYPE;
        v_role_name roles.role_name%TYPE;
    BEGIN
        SELECT u.is_active, r.role_name
        INTO v_is_active, v_role_name
        FROM users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE u.user_id = p_caller_id;

        IF NVL(UPPER(v_is_active), 'N') <> 'Y' THEN
            RAISE_APPLICATION_ERROR(-20002, 'User account is inactive.');
        END IF;

        IF INSTR(
            ',' || UPPER(p_allowed_roles) || ',',
            ',' || UPPER(v_role_name) || ','
        ) = 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Your role is not authorized.');
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'User does not exist.');
    END verify_user_access;


    ------------------------------------------------------------------
    -- PRIVATE DECISION VALIDATION
    ------------------------------------------------------------------
    PROCEDURE validate_decision(p_decision IN VARCHAR2) IS
    BEGIN
        IF p_decision IS NULL
           OR UPPER(TRIM(p_decision)) NOT IN ('APPROVED', 'REJECTED') THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Decision must be APPROVED or REJECTED.'
            );
        END IF;
    END validate_decision;


    ------------------------------------------------------------------
    -- VIEW LEAST VISITED COUNTRIES
    ------------------------------------------------------------------
    PROCEDURE view_least_visited_countries(
        p_caller_id IN users.user_id%TYPE,
        p_top_n IN NUMBER DEFAULT 10
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin,Analyst');

        IF p_top_n IS NULL OR p_top_n < 1 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Top N must be greater than zero.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('LEAST VISITED COUNTRIES');

        FOR rec IN (
            SELECT c.country_name,
                   r.region_name,
                   NVL(c.dominant_asset_type, 'Mixed') asset_type,
                   ROUND(AVG(ts.tourist_arrivals)) avg_arrivals
            FROM countries c
            JOIN regions r ON r.region_id = c.region_id
            JOIN tourism_stats ts ON ts.country_id = c.country_id
            GROUP BY c.country_name, r.region_name, c.dominant_asset_type
            ORDER BY avg_arrivals
            FETCH FIRST p_top_n ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.country_name || ' | ' ||
                rec.region_name || ' | ' ||
                rec.asset_type || ' | ' ||
                TO_CHAR(rec.avg_arrivals, '999,999,999')
            );
        END LOOP;
    END view_least_visited_countries;


    ------------------------------------------------------------------
    -- VIEW PROMOTION STRATEGIES
    ------------------------------------------------------------------
    PROCEDURE view_promotion_strategies(
        p_caller_id IN users.user_id%TYPE,
        p_focus_area IN VARCHAR2 DEFAULT 'ALL'
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Analyst,Officer,Admin');

        FOR rec IN (
            SELECT c.country_name,
                   c.tourism_tier,
                   ps.focus_area,
                   ps.recommended_action,
                   (SELECT COUNT(*)
                    FROM attractions a
                    WHERE a.country_id = c.country_id) registered_sites
            FROM promotion_strategies ps
            JOIN countries c ON c.country_id = ps.country_id
            WHERE UPPER(NVL(p_focus_area, 'ALL')) = 'ALL'
               OR UPPER(ps.focus_area) = UPPER(p_focus_area)
            ORDER BY c.country_name
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.country_name || ' | ' ||
                NVL(rec.tourism_tier, 'Emerging') || ' | ' ||
                rec.focus_area || ' | Sites: ' ||
                rec.registered_sites
            );
            DBMS_OUTPUT.PUT_LINE(rec.recommended_action);
        END LOOP;
    END view_promotion_strategies;


    ------------------------------------------------------------------
    -- VIEW COUNTRY FORECAST
    ------------------------------------------------------------------
    PROCEDURE view_country_forecast(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN countries.country_id%TYPE
    ) IS
        v_country_name countries.country_name%TYPE;
    BEGIN
        verify_user_access(p_caller_id, 'Analyst,Officer,Admin');

        SELECT country_name
        INTO v_country_name
        FROM countries
        WHERE country_id = p_country_id;

        DBMS_OUTPUT.PUT_LINE('FORECAST FOR ' || v_country_name);

        FOR rec IN (
            SELECT target_year,
                   moving_avg_pred,
                   regression_pred,
                   selected_model,
                   predicted_arrivals
            FROM tourism_forecasts
            WHERE country_id = p_country_id
            ORDER BY target_year
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.target_year || ' | ' ||
                rec.moving_avg_pred || ' | ' ||
                rec.regression_pred || ' | ' ||
                rec.selected_model || ' | ' ||
                rec.predicted_arrivals
            );
        END LOOP;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20004, 'Country not found.');
    END view_country_forecast;


    ------------------------------------------------------------------
    -- UPDATE ALERT THRESHOLD - ADMIN ONLY
    ------------------------------------------------------------------
    PROCEDURE update_alert_threshold(
        p_caller_id IN users.user_id%TYPE,
        p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
        p_new_growth IN alert_thresholds.min_growth_pct%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin');

        IF p_new_arrivals IS NULL OR p_new_arrivals <= 0
           OR p_new_growth IS NULL OR p_new_growth < 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid threshold values.');
        END IF;

        UPDATE alert_thresholds
        SET min_annual_arrivals = p_new_arrivals,
            min_growth_pct = p_new_growth,
            updated_by = p_caller_id,
            updated_at = SYSTIMESTAMP
        WHERE threshold_id = 1;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Threshold record ID 1 was not found.');
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Alert thresholds updated.');

    END update_alert_threshold;


    ------------------------------------------------------------------
    -- REJECTED RECORDS REPORT
    ------------------------------------------------------------------
    PROCEDURE view_rejected_records_report(
        p_caller_id IN users.user_id%TYPE,
        p_sample_n IN NUMBER DEFAULT 5
    ) IS
        v_clean_cnt NUMBER;
        v_reject_cnt NUMBER;
    BEGIN
        verify_user_access(p_caller_id, 'Officer,Admin');

        IF p_sample_n IS NULL OR p_sample_n < 1 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Sample size must be positive.');
        END IF;

        SELECT COUNT(*) INTO v_clean_cnt FROM tourism_stats;
        SELECT COUNT(*) INTO v_reject_cnt FROM rejected_records;

        DBMS_OUTPUT.PUT_LINE('Clean production rows: ' || v_clean_cnt);
        DBMS_OUTPUT.PUT_LINE('Rejected rows: ' || v_reject_cnt);

        FOR rec IN (
            SELECT rejection_reason, COUNT(*) total_rejected
            FROM rejected_records
            GROUP BY rejection_reason
            ORDER BY total_rejected DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.rejection_reason || ': ' || rec.total_rejected
            );
        END LOOP;

        FOR rec IN (
            SELECT reject_id, rejection_reason
            FROM rejected_records
            ORDER BY reject_id DESC
            FETCH FIRST p_sample_n ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Rejected #' || rec.reject_id || ': ' ||
                rec.rejection_reason
            );
        END LOOP;
    END view_rejected_records_report;


    ------------------------------------------------------------------
    -- TOGGLE USER STATUS
    ------------------------------------------------------------------
    PROCEDURE toggle_user_status(
        p_caller_id IN users.user_id%TYPE,
        p_target_user IN users.user_id%TYPE,
        p_new_status IN users.is_active%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin');

        IF p_new_status IS NULL OR UPPER(p_new_status) NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(-20004, 'Status must be Y or N.');
        END IF;

        UPDATE users
        SET is_active = UPPER(p_new_status)
        WHERE user_id = p_target_user;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Target user not found.');
        END IF;

        COMMIT;
    END toggle_user_status;


    ------------------------------------------------------------------
    -- AUDIT LOG
    ------------------------------------------------------------------
    PROCEDURE view_audit_log(
        p_caller_id IN users.user_id%TYPE,
        p_limit IN NUMBER DEFAULT 15
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin');

        IF p_limit IS NULL OR p_limit < 1 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Limit must be positive.');
        END IF;

        FOR rec IN (
            SELECT audit_id,
                   table_name,
                   action_type,
                   changed_by,
                   change_timestamp
            FROM audit_log
            ORDER BY audit_id DESC
            FETCH FIRST p_limit ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.audit_id || ' | ' ||
                TO_CHAR(rec.change_timestamp, 'YYYY-MM-DD HH24:MI:SS') ||
                ' | ' || rec.table_name || ' | ' ||
                rec.action_type || ' | ' ||
                NVL(TO_CHAR(rec.changed_by), 'SYSTEM')
            );
        END LOOP;
    END view_audit_log;


    ------------------------------------------------------------------
    -- GENERATE TOURISM FORECASTS
    -----------------------------------------------------------------                        

PROCEDURE generate_tourism_forecasts(
    p_caller_id IN users.user_id%TYPE,
    p_target_year IN NUMBER DEFAULT 2025
) IS
    v_min_growth       NUMBER;
    v_mov_avg          NUMBER;
    v_regr             NUMBER;
    v_err_mov          NUMBER;
    v_err_regr         NUMBER;
    v_chosen           VARCHAR2(30);
    v_final            NUMBER;
    v_growth           NUMBER;
    v_holdout_mov      NUMBER;
    v_holdout_regr     NUMBER;
    v_existing_alert   NUMBER;
BEGIN
    verify_user_access(p_caller_id, 'Officer,Admin');

    IF p_target_year IS NULL OR p_target_year < 2000 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Invalid forecast year.');
    END IF;

    SELECT min_growth_pct
    INTO v_min_growth
    FROM alert_thresholds
    WHERE threshold_id = 1;

    DELETE FROM tourism_forecasts
    WHERE target_year = p_target_year;

    FOR rec IN (
        WITH ranked_stats AS (
            SELECT
                ts.country_id,
                ts.record_year,
                ts.tourist_arrivals,
                ROW_NUMBER() OVER (
                    PARTITION BY ts.country_id
                    ORDER BY ts.record_year DESC
                ) AS rn
            FROM tourism_stats ts
            WHERE ts.tourist_arrivals IS NOT NULL
        ),
        country_metrics AS (
            SELECT
                country_id,
                COUNT(*) AS record_count,

                MAX(CASE WHEN rn = 1
                    THEN tourist_arrivals END) AS latest_actual,

                MAX(CASE WHEN rn = 1
                    THEN record_year END) AS latest_year,

                AVG(CASE WHEN rn <= 3
                    THEN tourist_arrivals END) AS mov_avg_pred,

                AVG(CASE WHEN rn BETWEEN 2 AND 4
                    THEN tourist_arrivals END) AS holdout_mov,

                REGR_SLOPE(
                    CASE WHEN rn > 1 THEN tourist_arrivals END,
                    CASE WHEN rn > 1 THEN record_year END
                ) AS holdout_slope,

                REGR_INTERCEPT(
                    CASE WHEN rn > 1 THEN tourist_arrivals END,
                    CASE WHEN rn > 1 THEN record_year END
                ) AS holdout_intercept,

                REGR_SLOPE(
                    tourist_arrivals,
                    record_year
                ) AS full_slope,

                REGR_INTERCEPT(
                    tourist_arrivals,
                    record_year
                ) AS full_intercept

            FROM ranked_stats
            GROUP BY country_id
            HAVING COUNT(*) >= 5
        )
        SELECT
            c.country_id,
            m.latest_actual,
            m.latest_year,
            m.mov_avg_pred,

            GREATEST(
                NVL(
                    m.full_slope * p_target_year
                    + m.full_intercept, 0
                ),
                0
            ) AS regr_pred,

            m.holdout_mov,

            GREATEST(
                NVL(
                    m.holdout_slope * m.latest_year
                    + m.holdout_intercept, 0
                ),
                0
            ) AS holdout_regr

        FROM country_metrics m
        JOIN countries c
            ON c.country_id = m.country_id
    ) LOOP

        v_mov_avg := GREATEST(NVL(rec.mov_avg_pred, 0), 0);
        v_regr := GREATEST(NVL(rec.regr_pred, 0), 0);

        v_holdout_mov := GREATEST(NVL(rec.holdout_mov, 0), 0);
        v_holdout_regr := GREATEST(NVL(rec.holdout_regr, 0), 0);

        v_err_mov := ABS(v_holdout_mov - rec.latest_actual);
        v_err_regr := ABS(v_holdout_regr - rec.latest_actual);

        -- MODEL SELECTION
        -- Avoid selecting a zero forecast when the other model
        -- provides a positive forecast.
        IF v_mov_avg = 0 AND v_regr > 0 THEN

            v_chosen := 'Oracle Linear Regression';
            v_final := ROUND(v_regr);

        ELSIF v_regr = 0 AND v_mov_avg > 0 THEN

            v_chosen := '3-Year Moving Average';
            v_final := ROUND(v_mov_avg);

        ELSIF v_err_regr < v_err_mov THEN

            v_chosen := 'Oracle Linear Regression';
            v_final := ROUND(v_regr);

        ELSE

            v_chosen := '3-Year Moving Average';
            v_final := ROUND(v_mov_avg);

        END IF;

        -- SAVE FORECAST
        INSERT INTO tourism_forecasts (
            forecast_id,
            country_id,
            target_year,
            moving_avg_pred,
            regression_pred,
            selected_model,
            predicted_arrivals
        ) VALUES (
            (SELECT NVL(MAX(forecast_id), 0) + 1
             FROM tourism_forecasts),
            rec.country_id,
            p_target_year,
            ROUND(v_mov_avg),
            ROUND(v_regr),
            v_chosen,
            v_final
        );

        -- CHECK PROJECTED GROWTH
        IF NVL(rec.latest_actual, 0) > 0 THEN

            v_growth :=
                ((v_final - rec.latest_actual) /
                 rec.latest_actual) * 100;

            IF v_growth < v_min_growth THEN

                -- CHECK FOR AN EXISTING OPEN ALERT
                SELECT COUNT(*)
                INTO v_existing_alert
                FROM country_alerts
                WHERE country_id = rec.country_id
                  AND alert_type = 'Stagnant Growth'
                  AND status = 'Open';

                -- INSERT ONLY IF NO OPEN ALERT EXISTS
                IF v_existing_alert = 0 THEN

                    INSERT INTO country_alerts (
                        alert_id,
                        country_id,
                        alert_type,
                        alert_message,
                        created_at,
                        status
                    ) VALUES (
                        (SELECT NVL(MAX(alert_id), 0) + 1
                         FROM country_alerts),
                        rec.country_id,
                        'Stagnant Growth',
                        'Projected growth (' ||
                        ROUND(v_growth, 2) ||
                        '%) is below threshold (' ||
                        v_min_growth || '%).',
                        SYSTIMESTAMP,
                        'Open'
                    );

                END IF;
            END IF;
        END IF;

    END LOOP;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Forecasts generated successfully for ' || p_target_year
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END generate_tourism_forecasts;




    ------------------------------------------------------------------
    -- LEGACY ATTRACTION ENTRY: ADMIN ONLY
    ------------------------------------------------------------------
    PROCEDURE add_attraction_asset(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN attractions.country_id%TYPE,
        p_category_id IN attractions.category_id%TYPE,
        p_attraction_name IN attractions.attraction_name%TYPE,
        p_is_unesco IN attractions.is_unesco%TYPE,
        p_rating IN attractions.visitor_rating%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin');

        IF p_attraction_name IS NULL
           OR p_is_unesco IS NULL
           OR UPPER(p_is_unesco) NOT IN ('Y', 'N')
           OR (p_rating IS NOT NULL AND (p_rating < 1 OR p_rating > 5)) THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid attraction details.');
        END IF;

        INSERT INTO attractions (
            country_id, category_id, attraction_name,
            is_unesco, visitor_rating
        ) VALUES (
            p_country_id, p_category_id, TRIM(p_attraction_name),
            UPPER(p_is_unesco), p_rating
        );

        COMMIT;
    END add_attraction_asset;


    ------------------------------------------------------------------
    -- LEGACY POLICY ENTRY DISABLED
    -- New policies must include an alert and use submit_promotion_policy.
    ------------------------------------------------------------------
    PROCEDURE add_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN promotion_strategies.country_id%TYPE,
        p_focus_area IN promotion_strategies.focus_area%TYPE,
        p_action_plan IN promotion_strategies.recommended_action%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Officer,Admin');

        RAISE_APPLICATION_ERROR(
            -20004,
            'Use SUBMIT_PROMOTION_POLICY. A valid ALERT_ID is required.'
        );
    END add_promotion_policy;


    ------------------------------------------------------------------
    -- LEGACY POLICY CONFIRMATION
    ------------------------------------------------------------------
    PROCEDURE approve_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_strategy_id IN promotion_strategies.strategy_id%TYPE
    ) IS
    BEGIN
        verify_user_access(p_caller_id, 'Admin');

        UPDATE promotion_strategies
        SET recommended_action =
            REPLACE(
                recommended_action,
                '[PENDING ADMIN APPROVAL] ',
                '[CONFIRMED BY ADMIN] '
            )
        WHERE strategy_id = p_strategy_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Policy not found.');
        END IF;

        COMMIT;
    END approve_promotion_policy;


    ------------------------------------------------------------------
    -- OFFICER: SUBMIT ATTRACTION
    ------------------------------------------------------------------
    PROCEDURE submit_attraction(
        
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN attractions.country_id%TYPE,
        p_category_id IN attractions.category_id%TYPE,
        p_attraction_name IN attractions.attraction_name%TYPE,
        p_is_unesco IN attractions.is_unesco%TYPE,
        p_rating IN attractions.visitor_rating%TYPE,
        p_annual_site_visitors IN attractions.annual_site_visitors%TYPE
    ) IS
    v_submission_id attraction_submissions.submission_id%TYPE;
    BEGIN
        verify_user_access(p_caller_id, 'Officer,Admin');

        IF p_attraction_name IS NULL
           OR p_is_unesco IS NULL
           OR UPPER(p_is_unesco) NOT IN ('Y', 'N')
           OR (p_rating IS NOT NULL AND (p_rating < 1 OR p_rating > 5))
           OR (p_annual_site_visitors IS NOT NULL
               AND p_annual_site_visitors < 0) THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid attraction submission.');
        END IF;

        INSERT INTO attraction_submissions (
            country_id, category_id, attraction_name,
            is_unesco, visitor_rating, annual_site_visitors,
            submitted_by, submitted_at, review_status
        ) VALUES (
            p_country_id, p_category_id, TRIM(p_attraction_name),
            UPPER(p_is_unesco), p_rating, NVL(p_annual_site_visitors, 0),
            p_caller_id, SYSTIMESTAMP, 'Pending'
        )
        RETURNING submission_id INTO v_submission_id;
        
            write_audit_log(
            p_table_name => 'ATTRACTION_SUBMISSIONS',
            p_action_type => 'SUBMIT',
            p_record_id => TO_CHAR(v_submission_id),
            p_user_id => p_caller_id,
            p_old_value => NULL,
            p_new_value => 'Attraction submitted: ' || TRIM(p_attraction_name) ||
                           '; Review Status: Pending'
        );
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Attraction submitted for Admin review.');

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END submit_attraction;


    ------------------------------------------------------------------
    -- OFFICER: SUBMIT PROMOTION POLICY
    ------------------------------------------------------------------
    PROCEDURE submit_promotion_policy(
        p_caller_id IN users.user_id%TYPE,
        p_country_id IN promotion_strategies.country_id%TYPE,
        p_alert_id IN promotion_strategies.alert_id%TYPE,
        p_focus_area IN promotion_strategies.focus_area%TYPE,
        p_action_plan IN promotion_strategies.recommended_action%TYPE
    ) IS
        v_alert_country_id country_alerts.country_id%TYPE;
        v_submission_id policy_submissions.submission_id%TYPE;
    BEGIN
        verify_user_access(p_caller_id, 'Officer,Admin');

        IF p_focus_area IS NULL OR p_action_plan IS NULL THEN
            RAISE_APPLICATION_ERROR(-20004, 'Focus area and action plan are required.');
        END IF;

        SELECT country_id
        INTO v_alert_country_id
        FROM country_alerts
        WHERE alert_id = p_alert_id;

        IF v_alert_country_id <> p_country_id THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'The selected alert does not belong to the selected country.'
            );
        END IF;

        INSERT INTO policy_submissions (
            country_id, alert_id, focus_area, recommended_action,
            submitted_by, submitted_at, review_status
        ) VALUES (
            p_country_id, p_alert_id, TRIM(p_focus_area),
            TRIM(p_action_plan), p_caller_id, SYSTIMESTAMP, 'Pending'
        )
        RETURNING submission_id INTO v_submission_id;
                write_audit_log(
            p_table_name => 'POLICY_SUBMISSIONS',
            p_action_type => 'SUBMIT',
            p_record_id => TO_CHAR(v_submission_id),
            p_user_id => p_caller_id,
            p_old_value => NULL,
            p_new_value => 'Promotion policy submitted: ' ||
                           TRIM(p_focus_area) ||
                           '; Review Status: Pending'
        );

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Promotion policy submitted for Admin review.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20004, 'Selected alert does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END submit_promotion_policy;


    ------------------------------------------------------------------
    -- OFFICER: SUBMIT THRESHOLD CHANGE
    ------------------------------------------------------------------
    PROCEDURE submit_threshold_change(
    p_caller_id IN users.user_id%TYPE,
    p_new_arrivals IN alert_thresholds.min_annual_arrivals%TYPE,
    p_new_growth IN alert_thresholds.min_growth_pct%TYPE
) IS
    v_request_id threshold_change_requests.request_id%TYPE;
BEGIN
    verify_user_access(p_caller_id, 'Officer,Admin');

    IF p_new_arrivals IS NULL OR p_new_arrivals <= 0
       OR p_new_growth IS NULL OR p_new_growth < 0 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Invalid proposed threshold values.');
    END IF;

    INSERT INTO threshold_change_requests (
        proposed_arrivals, proposed_growth,
        submitted_by, submitted_at, review_status
    ) VALUES (
        p_new_arrivals, p_new_growth,
        p_caller_id, SYSTIMESTAMP, 'Pending'
    )
    RETURNING request_id INTO v_request_id;

    write_audit_log(
        p_table_name => 'THRESHOLD_CHANGE_REQUESTS',
        p_action_type => 'SUBMIT',
        p_record_id => TO_CHAR(v_request_id),
        p_user_id => p_caller_id,
        p_old_value => NULL,
        p_new_value => 'Proposed Arrivals: ' || TO_CHAR(p_new_arrivals) ||
                       '; Proposed Growth: ' || TO_CHAR(p_new_growth) ||
                       '; Review Status: Pending'
    );

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Threshold change submitted for Admin review.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END submit_threshold_change;

    ------------------------------------------------------------------
    -- ADMIN: APPROVE OR REJECT ATTRACTION
    ------------------------------------------------------------------
    PROCEDURE approve_attraction_submission(
        p_admin_id IN users.user_id%TYPE,
        p_submission_id IN attraction_submissions.submission_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    ) IS
        v_row attraction_submissions%ROWTYPE;
        v_decision VARCHAR2(20);
    BEGIN
        verify_user_access(p_admin_id, 'Admin');
        validate_decision(p_decision);
        v_decision := UPPER(TRIM(p_decision));

        SELECT *
        INTO v_row
        FROM attraction_submissions
        WHERE submission_id = p_submission_id
        FOR UPDATE;

        IF UPPER(v_row.review_status) <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20004, 'This submission has already been reviewed.');
        END IF;

        IF v_decision = 'APPROVED' THEN
            INSERT INTO attractions (
                country_id, category_id, attraction_name,
                is_unesco, visitor_rating, annual_site_visitors
            ) VALUES (
                v_row.country_id, v_row.category_id, v_row.attraction_name,
                v_row.is_unesco, v_row.visitor_rating,
                v_row.annual_site_visitors
            );
        END IF;

        UPDATE attraction_submissions
        SET review_status =
        CASE
            WHEN v_decision = 'APPROVED' THEN 'Approved'
            WHEN v_decision = 'REJECTED' THEN 'Rejected'
        END,
            reviewed_by = p_admin_id,
            reviewed_at = SYSTIMESTAMP,
            admin_comment = p_comment
        WHERE submission_id = p_submission_id;

        write_audit_log(
            p_table_name => 'ATTRACTION_SUBMISSIONS',
            p_action_type => CASE
                WHEN v_decision = 'APPROVED' THEN 'APPROVE'
                ELSE 'REJECT'
            END,
            p_record_id => TO_CHAR(p_submission_id),
            p_user_id => p_admin_id,
            p_old_value => 'Review Status: Pending',
            p_new_value => 'Review Status: ' || v_decision ||
                           '; Comment: ' || NVL(p_comment, 'No comment')
        );

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Attraction submission ' || v_decision || '.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20004, 'Attraction submission not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END approve_attraction_submission;


    ------------------------------------------------------------------
    -- ADMIN: APPROVE OR REJECT POLICY
    ------------------------------------------------------------------
    PROCEDURE approve_policy_submission(
        p_admin_id IN users.user_id%TYPE,
        p_submission_id IN policy_submissions.submission_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    ) IS
        v_row policy_submissions%ROWTYPE;
        v_decision VARCHAR2(20);
    BEGIN
        verify_user_access(p_admin_id, 'Admin');
        validate_decision(p_decision);
        v_decision := UPPER(TRIM(p_decision));

        SELECT *
        INTO v_row
        FROM policy_submissions
        WHERE submission_id = p_submission_id
        FOR UPDATE;

        IF UPPER(v_row.review_status) <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20004, 'This submission has already been reviewed.');
        END IF;

        IF v_decision = 'APPROVED' THEN
            INSERT INTO promotion_strategies (
                country_id, alert_id, focus_area,
                recommended_action, generated_date
            ) VALUES (
                v_row.country_id, v_row.alert_id, v_row.focus_area,
                v_row.recommended_action, SYSDATE
            );
        END IF;

       UPDATE policy_submissions
SET review_status =
    CASE
        WHEN v_decision = 'APPROVED' THEN 'Approved'
        WHEN v_decision = 'REJECTED' THEN 'Rejected'
    END,
    reviewed_by = p_admin_id,
    reviewed_at = SYSTIMESTAMP,
    admin_comment = p_comment
WHERE submission_id = p_submission_id;
write_audit_log(
    p_table_name => 'POLICY_SUBMISSIONS',
    p_action_type => CASE
        WHEN v_decision = 'APPROVED' THEN 'APPROVE'
        ELSE 'REJECT'
    END,
    p_record_id => TO_CHAR(p_submission_id),
    p_user_id => p_admin_id,
    p_old_value => 'Review Status: Pending',
    p_new_value => 'Review Status: ' || v_decision ||
                   '; Comment: ' || NVL(p_comment, 'No comment')
);

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Policy submission ' || v_decision || '.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20004, 'Policy submission not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END approve_policy_submission;


    ------------------------------------------------------------------
    -- ADMIN: APPROVE OR REJECT THRESHOLD CHANGE
    ------------------------------------------------------------------
    PROCEDURE approve_threshold_change(
        p_admin_id IN users.user_id%TYPE,
        p_request_id IN threshold_change_requests.request_id%TYPE,
        p_decision IN VARCHAR2,
        p_comment IN VARCHAR2 DEFAULT NULL
    ) IS
        v_row threshold_change_requests%ROWTYPE;
        v_decision VARCHAR2(20);
    BEGIN
        verify_user_access(p_admin_id, 'Admin');
        validate_decision(p_decision);
        v_decision := UPPER(TRIM(p_decision));

        SELECT *
        INTO v_row
        FROM threshold_change_requests
        WHERE request_id = p_request_id
        FOR UPDATE;

        IF UPPER(v_row.review_status) <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20004, 'This request has already been reviewed.');
        END IF;

        IF v_decision = 'APPROVED' THEN
            UPDATE alert_thresholds
            SET min_annual_arrivals = v_row.proposed_arrivals,
                min_growth_pct = v_row.proposed_growth,
                updated_by = p_admin_id,
                updated_at = SYSTIMESTAMP
            WHERE threshold_id = 1;

            IF SQL%ROWCOUNT = 0 THEN
                RAISE_APPLICATION_ERROR(-20004, 'Threshold record ID 1 was not found.');
            END IF;
        END IF;

        UPDATE threshold_change_requests
SET review_status =
    CASE
        WHEN v_decision = 'APPROVED' THEN 'Approved'
        WHEN v_decision = 'REJECTED' THEN 'Rejected'
    END,
            reviewed_by = p_admin_id,
            reviewed_at = SYSTIMESTAMP,
            admin_comment = p_comment
        WHERE request_id = p_request_id;
        write_audit_log(
    p_table_name => 'THRESHOLD_CHANGE_REQUESTS',
    p_action_type => CASE
        WHEN v_decision = 'APPROVED' THEN 'APPROVE'
        ELSE 'REJECT'
    END,
    p_record_id => TO_CHAR(p_request_id),
    p_user_id => p_admin_id,
    p_old_value => 'Review Status: Pending',
    p_new_value => 'Review Status: ' || v_decision ||
                   '; Comment: ' || NVL(p_comment, 'No comment')
);

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Threshold request ' || v_decision || '.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20004, 'Threshold request not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END approve_threshold_change;

END afritour_core_pkg;
/
CREATE OR REPLACE VIEW vw_ai_country_summary AS
SELECT c.country_name,
       r.region_name,
       c.tourism_tier,
       NVL(c.dominant_asset_type, 'Balanced') dominant_asset_type,
       ts.avg_annual_arrivals,
       ts.avg_annual_receipts_usd,
       NVL(a.registered_attractions, 0) registered_attractions,
       NVL(a.unesco_sites, 0) unesco_sites
FROM countries c
JOIN regions r
  ON r.region_id = c.region_id
LEFT JOIN (
    SELECT country_id,
           ROUND(AVG(tourist_arrivals)) avg_annual_arrivals,
           ROUND(AVG(tourism_receipts_usd)) avg_annual_receipts_usd
    FROM tourism_stats
    GROUP BY country_id
) ts
  ON ts.country_id = c.country_id
LEFT JOIN (
    SELECT country_id,
           COUNT(*) registered_attractions,
           SUM(CASE WHEN is_unesco = 'Y' THEN 1 ELSE 0 END) unesco_sites
    FROM attractions
    GROUP BY country_id
) a
  ON a.country_id = c.country_id;
/

CREATE OR REPLACE VIEW vw_ai_promotion_plans AS
SELECT c.country_name,
       r.region_name,
       ca.alert_type,
       ca.status alert_status,
       ps.focus_area,
       ps.recommended_action
FROM promotion_strategies ps
JOIN countries c
  ON c.country_id = ps.country_id
JOIN regions r
  ON r.region_id = c.region_id
LEFT JOIN country_alerts ca
  ON ca.alert_id = ps.alert_id;
/

CREATE OR REPLACE VIEW vw_ai_forecasts AS
SELECT c.country_name,
       r.region_name,
       tf.target_year,
       ROUND(tf.moving_avg_pred) moving_avg_forecast,
       ROUND(tf.regression_pred) linear_regression_forecast,
       tf.selected_model,
       ROUND(tf.predicted_arrivals) final_predicted_arrivals
FROM tourism_forecasts tf
JOIN countries c
  ON c.country_id = tf.country_id
JOIN regions r
  ON r.region_id = c.region_id;
/

SHOW ERRORS PACKAGE afritour_core_pkg;

SHOW ERRORS PACKAGE BODY afritour_core_pkg;


SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'AFRITOUR_CORE_PKG',
    'VW_AI_COUNTRY_SUMMARY',
    'VW_AI_PROMOTION_PLANS',
    'VW_AI_FORECASTS'
)
ORDER BY object_type, object_name;


BEGIN
    afritour_core_pkg.submit_attraction(
        p_caller_id            => 2,
        p_country_id           => 17,
        p_category_id          => 1,
        p_attraction_name      => 'Rwanda Tourism Test Attraction',
        p_is_unesco            => 'N',
        p_rating               => 4.5,
        p_annual_site_visitors => 10000
    );
END;
/
SELECT *
FROM attraction_submissions
ORDER BY submitted_at DESC;


BEGIN
    afritour_core_pkg.approve_attraction_submission(
        p_admin_id      => 1,
        p_submission_id => 1,
        p_decision      => 'APPROVED',
        p_comment       => 'Verified and approved.'
    );
END;
/








