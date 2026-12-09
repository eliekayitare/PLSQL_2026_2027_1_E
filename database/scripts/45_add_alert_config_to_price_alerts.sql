-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 45_add_alert_config_to_price_alerts.sql
-- Author: MANZI KEVIN
-- Purpose: Link price alerts to their threshold configuration
-- ============================================================

-- Add the configuration reference to existing alerts.
-- Nullable so existing records remain valid.

ALTER TABLE PRICE_ALERTS
ADD (
    ALERT_CONFIG_ID NUMBER
);

-- Create the foreign key relationship.

ALTER TABLE PRICE_ALERTS
ADD CONSTRAINT FK_PRICE_ALERTS_CONFIG
FOREIGN KEY (ALERT_CONFIG_ID)
REFERENCES PRICE_ALERT_CONFIGS (ALERT_CONFIG_ID);

-- Verify the new column.

SELECT
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'PRICE_ALERTS'
  AND COLUMN_NAME = 'ALERT_CONFIG_ID';

-- Verify the foreign key.

SELECT
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'PRICE_ALERTS'
  AND CONSTRAINT_NAME = 'FK_PRICE_ALERTS_CONFIG';