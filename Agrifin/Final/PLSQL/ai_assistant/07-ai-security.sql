-- Run once as a DBA, replacing LECTURER if the project schema owner changes.
-- Run after the core schema, WFP staging tables, prediction table, and farmer
-- context migration exist. This role provides read-only application-table access.
CREATE ROLE agrifin_ai_readonly;

GRANT SELECT ON LECTURER.PROVINCES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.DISTRICTS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.MARKETS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.COMMODITY_CATEGORIES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.COMMODITIES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.FOOD_PRICES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.PRICE_OUTLIERS_LOG TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.FARMERS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.FARMER_PSEUDONYMS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.HARVEST_SEASONS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.HARVESTS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.LOANS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.REPAYMENTS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.TRANSACTION_AUDIT TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.WFP_RAW_PRICES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.WFP_RAW_MARKETS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.MAIZE_PRICE_PREDICTIONS TO agrifin_ai_readonly;

-- Separately, create a dedicated account with a securely set password, then:
-- GRANT CREATE SESSION TO AI_ANALYST;
-- GRANT AGRIFIN_AI_READONLY TO AI_ANALYST;
-- Never grant this role to LECTURER or grant the AI account DML/DDL privileges.
