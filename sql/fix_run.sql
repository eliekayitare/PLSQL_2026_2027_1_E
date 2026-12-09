-- fix_run.sql : the chatbot's forecast view now shows only the chosen model's
-- forecasts (the official forecast). All models stay in v_ai_model_comparison.
PROMPT ===== recreate v_ai_forecasts =====
-- Prediction results: only the CHOSEN model's forecasts (the official forecast);
-- all three models stay visible in v_ai_model_comparison
CREATE OR REPLACE VIEW v_ai_forecasts AS
SELECT f.force_name AS police_force, p.target_metric, p.period_start AS week_start, p.period_end AS week_end,
       p.model_name, ROUND(p.predicted_value, 1) AS predicted_collisions,
       ROUND(p.threshold_value, 1) AS warning_threshold, p.exceeds_threshold
  FROM predictions p
  JOIN police_forces f ON f.police_force_code = p.police_force_code
  JOIN model_evaluations e ON e.model_name = p.model_name AND e.target_metric = p.target_metric
                          AND e.is_selected = 'Y'
WITH READ ONLY;

GRANT SELECT ON v_ai_forecasts TO rsams_ai;
SELECT police_force, week_start, predicted_collisions, warning_threshold
  FROM v_ai_forecasts WHERE exceeds_threshold = 'Y' ORDER BY week_start;
