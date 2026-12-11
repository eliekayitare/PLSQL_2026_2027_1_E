
-- ============================================================
-- GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
-- AI READ-ONLY DATABASE VIEWS
-- Author: Manzi Kevin
-- Script: 56_create_ai_readonly_views.sql
-- Purpose: Provide approved historical price information
--          for AI question answering.
-- ============================================================

CREATE OR REPLACE VIEW VW_AI_MARKET_PRICE_HISTORY AS
SELECT
    po.PRICE_OBSERVATION_ID,
    c.COUNTRY_ISO3,
    c.COUNTRY_NAME,
    m.MARKET_ID,
    m.MARKET_NAME,
    aa.ADMIN_AREA_NAME,
    co.COMMODITY_ID,
    co.COMMODITY_NAME,
    cc.CATEGORY_NAME,
    po.OBSERVATION_DATE,
    po.LOCAL_PRICE,
    po.USD_PRICE,
    po.CURRENCY_CODE,
    cur.CURRENCY_NAME,
    u.UNIT_CODE,
    u.DESCRIPTION AS UNIT_DESCRIPTION,
    po.PRICE_FLAG,
    po.PRICE_TYPE

FROM PRICE_OBSERVATIONS po

JOIN MARKETS m
    ON po.MARKET_ID = m.MARKET_ID

JOIN COUNTRIES c
    ON m.COUNTRY_ID = c.COUNTRY_ID

LEFT JOIN ADMIN_AREAS aa
    ON m.ADMIN_AREA_ID = aa.ADMIN_AREA_ID

JOIN COMMODITIES co
    ON po.COMMODITY_ID = co.COMMODITY_ID

LEFT JOIN COMMODITY_CATEGORIES cc
    ON co.CATEGORY_ID = cc.CATEGORY_ID

JOIN UNITS u
    ON po.UNIT_ID = u.UNIT_ID

JOIN CURRENCIES cur
    ON po.CURRENCY_CODE = cur.CURRENCY_CODE

WITH READ ONLY;
