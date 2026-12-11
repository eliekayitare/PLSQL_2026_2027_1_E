-- Run as the AgriFin schema owner after creating AGRIFIN_APP as a database
-- account. Keep direct business-table DML out of the web runtime account.

GRANT SELECT (app_user_id, username, farmer_id, status, created_at)
    ON app_users TO AGRIFIN_APP;
GRANT SELECT ON app_roles TO AGRIFIN_APP;
GRANT SELECT ON app_user_roles TO AGRIFIN_APP;
GRANT SELECT ON farmers TO AGRIFIN_APP;
GRANT SELECT ON districts TO AGRIFIN_APP;
GRANT SELECT ON provinces TO AGRIFIN_APP;
GRANT SELECT ON harvests TO AGRIFIN_APP;
GRANT SELECT ON harvest_seasons TO AGRIFIN_APP;
GRANT SELECT ON commodity_price_policies TO AGRIFIN_APP;
GRANT SELECT ON commodities TO AGRIFIN_APP;
GRANT SELECT ON loans TO AGRIFIN_APP;
GRANT SELECT ON harvest_sales TO AGRIFIN_APP;
GRANT SELECT ON repayments TO AGRIFIN_APP;
GRANT SELECT ON loan_repayment_schedules TO AGRIFIN_APP;
GRANT SELECT ON food_prices TO AGRIFIN_APP;
GRANT SELECT ON markets TO AGRIFIN_APP;
GRANT SELECT ON price_outliers_log TO AGRIFIN_APP;
GRANT SELECT ON transaction_audit TO AGRIFIN_APP;
GRANT SELECT ON v_ai_food_prices TO AGRIFIN_APP;
GRANT SELECT ON v_ai_maize_predictions TO AGRIFIN_APP;
GRANT SELECT ON v_loan_repayment_status TO AGRIFIN_APP;
GRANT SELECT ON v_district_loan_portfolio TO AGRIFIN_APP;
GRANT SELECT ON v_recent_harvest_price_deviations TO AGRIFIN_APP;

GRANT EXECUTE ON agrifin_auth_pkg TO AGRIFIN_APP;
GRANT EXECUTE ON agrifin_utils_pkg TO AGRIFIN_APP;
GRANT EXECUTE ON agrifin_workflow_pkg TO AGRIFIN_APP;
GRANT EXECUTE ON agrifin_admin_pkg TO AGRIFIN_APP;
