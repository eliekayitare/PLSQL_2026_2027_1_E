-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: price_alert_config_pkg.pkb
-- Author: MANZI KEVIN
-- Purpose: Implement secure alert threshold configuration
-- ============================================================

CREATE OR REPLACE PACKAGE BODY price_alert_config_pkg AS

    PROCEDURE create_config (
        p_user_id            IN  app_users.user_id%TYPE,
        p_config_name        IN  price_alert_configs.config_name%TYPE,
        p_alert_source       IN  price_alert_configs.alert_source%TYPE,
        p_threshold_percent  IN  price_alert_configs.threshold_percent%TYPE,
        p_alert_config_id    OUT price_alert_configs.alert_config_id%TYPE,
        p_effective_from     IN  price_alert_configs.effective_from%TYPE,
        p_effective_to       IN  price_alert_configs.effective_to%TYPE
    )
    IS
        v_config_name  price_alert_configs.config_name%TYPE;
        v_alert_source price_alert_configs.alert_source%TYPE;
    BEGIN
        --------------------------------------------------------
        -- 1. Verify that the user exists and is active.
        --------------------------------------------------------

        security_pkg.assert_active_user(p_user_id);

        --------------------------------------------------------
        -- 2. Verify threshold-management permission.
        --------------------------------------------------------

        security_pkg.require_permission(
            p_user_id,
            'MANAGE_ALERT_THRESHOLDS'
        );

        --------------------------------------------------------
        -- 3. Validate configuration name.
        --------------------------------------------------------

        v_config_name := TRIM(p_config_name);

        IF v_config_name IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Configuration name cannot be empty.'
            );
        END IF;

        --------------------------------------------------------
        -- 4. Validate alert source.
        --------------------------------------------------------

        v_alert_source := UPPER(TRIM(p_alert_source));

        IF v_alert_source IS NULL
           OR v_alert_source NOT IN (
               'OBSERVATION',
               'PREDICTION',
               'BOTH'
           )
        THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Invalid alert source. Use OBSERVATION, PREDICTION or BOTH.'
            );
        END IF;

        --------------------------------------------------------
        -- 5. Validate threshold percentage.
        --------------------------------------------------------

        IF p_threshold_percent IS NULL
           OR p_threshold_percent < 0
        THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'Threshold percentage must be zero or greater.'
            );
        END IF;

        --------------------------------------------------------
        -- 6. Validate effective dates.
        --------------------------------------------------------

        IF p_effective_from IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'Effective-from date is required.'
            );
        END IF;

        IF p_effective_to IS NOT NULL
           AND p_effective_to < p_effective_from
        THEN
            RAISE_APPLICATION_ERROR(
                -20014,
                'Effective-to date cannot precede effective-from date.'
            );
        END IF;

        --------------------------------------------------------
        -- 7. Insert the configuration.
        --------------------------------------------------------

        INSERT INTO price_alert_configs (
            config_name,
            alert_source,
            threshold_percent,
            is_active,
            effective_from,
            effective_to,
            configured_by,
            created_at
        )
        VALUES (
            v_config_name,
            v_alert_source,
            p_threshold_percent,
            'Y',
            p_effective_from,
            p_effective_to,
            p_user_id,
            SYSDATE
        )
        RETURNING alert_config_id
        INTO p_alert_config_id;

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20015,
                'A configuration with this name already exists.'
            );
    END create_config;

END price_alert_config_pkg;
/