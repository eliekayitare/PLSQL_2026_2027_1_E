-- ======================================================================================================================
-- SafeHer | 17b_ai_view_grants.sql
-- PURPOSE: The AI user may only SELECT from these views. It gets no tables, and it cannot insert, update or delete.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

CREATE OR REPLACE VIEW v_prediction_outlook AS
SELECT c.country_name, p.series_code, p.target_year, p.predicted_value, p.method
FROM predictions p
JOIN countries c ON c.country_code = p.country_code;

GRANT SELECT ON v_violence_values    TO safeher_ai;
GRANT SELECT ON v_rwanda_help_trend  TO safeher_ai;
GRANT SELECT ON v_ipv_ranking        TO safeher_ai;
GRANT SELECT ON v_ipve_history       TO safeher_ai;
GRANT SELECT ON v_prediction_outlook TO safeher_ai;