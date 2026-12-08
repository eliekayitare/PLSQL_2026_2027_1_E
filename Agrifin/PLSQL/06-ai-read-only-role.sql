-- Run with an account that can create roles and grant object privileges.
-- Grant this role only to a dedicated AI database user, never to the schema owner.
CREATE ROLE agrifin_ai_readonly;

GRANT SELECT ON v_ai_food_prices TO agrifin_ai_readonly;
GRANT SELECT ON v_ai_markets TO agrifin_ai_readonly;
GRANT SELECT ON v_ai_screening_summary TO agrifin_ai_readonly;
GRANT SELECT ON v_ai_maize_predictions TO agrifin_ai_readonly;
GRANT SELECT ON v_ai_farmer_eligibility TO agrifin_ai_readonly;
GRANT SELECT ON v_ai_business_rules TO agrifin_ai_readonly;

-- A DBA must grant AGRIFIN_AI_READONLY and CREATE SESSION to the dedicated AI user.
-- Do not grant that user direct privileges on base tables or other schema objects.
