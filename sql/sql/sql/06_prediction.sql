-- One row per household: the facts we predict from, and the real answer
CREATE OR REPLACE VIEW v_poverty_features AS
SELECT h.household_id,
       h.hh_size,
       h.area_type_id,
       w.is_clean AS clean_water,
       CASE WHEN hs.electricity_type_id IN (1, 2) THEN 1 ELSE 0 END AS grid_electricity,
       head.education_level_id AS head_education,
       CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END AS is_poor,
       -- Fixed 80/20 split: the same household always lands in the same group
       CASE WHEN MOD(ORA_HASH(h.household_id), 5) = 0 THEN 'TEST' ELSE 'TRAIN' END AS data_set
FROM household_clean h
JOIN household_poverty_clean hp ON hp.household_id = h.household_id
JOIN household_service hs ON hs.household_id = h.household_id
JOIN water_source w ON w.water_source_id = hs.water_source_id
JOIN (SELECT pc.household_id, pc.education_level_id
      FROM person_clean pc
      JOIN eicv7_person ep ON pc.person_id = TO_CHAR(ep.hhid) || '-' || TO_CHAR(ep.pid)
      WHERE ep.s1q2 = 1) head ON head.household_id = h.household_id;

      -- Group the features into bands (so each group has enough households)
CREATE OR REPLACE VIEW v_poverty_bands AS
SELECT f.*,
       CASE WHEN hh_size <= 2 THEN 1 WHEN hh_size <= 4 THEN 2 WHEN hh_size <= 6 THEN 3 ELSE 4 END AS size_band,
       CASE WHEN head_education = 0 THEN 0 WHEN head_education <= 3 THEN 1
            WHEN head_education <= 5 THEN 2 ELSE 3 END AS edu_band
FROM v_poverty_features f;

-- METHOD A: rule score (1 point each: no clean water, no grid electricity,
-- 6+ people, head with primary education or less)
CREATE OR REPLACE VIEW v_score_a AS
SELECT household_id, data_set, is_poor,
       (1 - clean_water) + (1 - grid_electricity)
       + CASE WHEN hh_size >= 6 THEN 1 ELSE 0 END
       + CASE WHEN head_education <= 3 THEN 1 ELSE 0 END AS score
FROM v_poverty_features;

CREATE OR REPLACE VIEW v_pred_a AS
SELECT household_id, data_set, is_poor, score,
       CASE WHEN score >= 3 THEN 1 ELSE 0 END AS predicted
FROM v_score_a;

-- METHOD B: segment rate (poverty rate of similar households in the TRAIN group)
CREATE OR REPLACE VIEW v_pred_b AS
WITH seg AS (
  SELECT size_band, area_type_id, clean_water, grid_electricity, edu_band, AVG(is_poor) AS rate
  FROM v_poverty_bands WHERE data_set = 'TRAIN'
  GROUP BY size_band, area_type_id, clean_water, grid_electricity, edu_band),
overall AS (SELECT AVG(is_poor) AS r FROM v_poverty_bands WHERE data_set = 'TRAIN')
SELECT b.household_id, b.data_set, b.is_poor,
       CASE WHEN NVL(s.rate, o.r) >= o.r THEN 1 ELSE 0 END AS predicted
FROM v_poverty_bands b
CROSS JOIN overall o
LEFT JOIN seg s ON s.size_band = b.size_band AND s.area_type_id = b.area_type_id
               AND s.clean_water = b.clean_water AND s.grid_electricity = b.grid_electricity
               AND s.edu_band = b.edu_band;

-- Compare the methods on the SAME test households
CREATE OR REPLACE VIEW v_prediction_eval AS
SELECT method, COUNT(*) AS test_households,
       ROUND(100 * AVG(CASE WHEN predicted = is_poor THEN 1 ELSE 0 END), 1) AS accuracy_pct,
       ROUND(100 * SUM(CASE WHEN predicted = 1 AND is_poor = 1 THEN 1 ELSE 0 END)
             / NULLIF(SUM(predicted), 0), 1) AS precision_pct,
       ROUND(100 * SUM(CASE WHEN predicted = 1 AND is_poor = 1 THEN 1 ELSE 0 END)
             / NULLIF(SUM(is_poor), 0), 1) AS recall_pct
FROM (SELECT 'RULE_SCORE' AS method, predicted, is_poor FROM v_pred_a WHERE data_set = 'TEST'
      UNION ALL
      SELECT 'SEGMENT_RATE', predicted, is_poor FROM v_pred_b WHERE data_set = 'TEST'
      UNION ALL
      SELECT 'BASELINE_NONE_POOR', 0, is_poor FROM v_pred_a WHERE data_set = 'TEST')
GROUP BY method;

-- Save predictions and use them in the system
CREATE OR REPLACE PACKAGE pkg_prediction AS
  PROCEDURE run_predictions(p_user IN VARCHAR2);
  PROCEDURE raise_risk_alerts(p_user IN VARCHAR2);
END pkg_prediction;
/

CREATE OR REPLACE PACKAGE BODY pkg_prediction AS
  PROCEDURE run_predictions(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'RUN_PREDICTION');
    DELETE FROM poverty_prediction;
    INSERT INTO poverty_prediction (household_id, method, predicted_status)
      SELECT household_id, 'RULE_SCORE', CASE WHEN predicted = 1 THEN 'POOR' ELSE 'NON_POOR' END FROM v_pred_a;
    INSERT INTO poverty_prediction (household_id, method, predicted_status)
      SELECT household_id, 'SEGMENT_RATE', CASE WHEN predicted = 1 THEN 'POOR' ELSE 'NON_POOR' END FROM v_pred_b;
    INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
      VALUES (p_user, 'DECISION', 'POVERTY_PREDICTION', 'ALL', 'predictions refreshed');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Predictions saved by ' || p_user || '.');
  END run_predictions;

  -- Warn users about households that are not poor now but are predicted poor (max 50 per run)
  PROCEDURE raise_risk_alerts(p_user IN VARCHAR2) IS
    v_count PLS_INTEGER;
  BEGIN
    pkg_security.check_access(p_user, 'RUN_PREDICTION');
    INSERT INTO poverty_alert (household_id, message)
      SELECT household_id, 'At risk: predicted poor (SEGMENT_RATE) but currently NON_POOR'
      FROM (SELECT pp.household_id
            FROM poverty_prediction pp
            JOIN household_poverty_clean hp ON hp.household_id = pp.household_id
            WHERE pp.method = 'SEGMENT_RATE' AND pp.predicted_status = 'POOR'
              AND hp.poverty_status = 'NON_POOR'
              AND NOT EXISTS (SELECT 1 FROM poverty_alert a WHERE a.household_id = pp.household_id)
            ORDER BY pp.household_id)
      WHERE ROWNUM <= 50;
    v_count := SQL%ROWCOUNT;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(v_count || ' risk alerts created.');
  END raise_risk_alerts;
END pkg_prediction;
/
SHOW ERRORS