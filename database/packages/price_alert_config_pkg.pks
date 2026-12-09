-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: price_alert_config_pkg.pks
-- Author: MANZI KEVIN
-- Purpose: Define secure alert configuration operations
-- ============================================================

CREATE OR REPLACE PACKAGE price_alert_config_pkg AS

    PROCEDURE create_config (
        p_user_id            IN  app_users.user_id%TYPE,
        p_config_name        IN  price_alert_configs.config_name%TYPE,
        p_alert_source       IN  price_alert_configs.alert_source%TYPE,
        p_threshold_percent  IN  price_alert_configs.threshold_percent%TYPE,
        p_alert_config_id    OUT price_alert_configs.alert_config_id%TYPE,
        p_effective_from     IN  price_alert_configs.effective_from%TYPE
                                  DEFAULT SYSDATE,
        p_effective_to       IN  price_alert_configs.effective_to%TYPE
                                  DEFAULT NULL
    );

END price_alert_config_pkg;
/