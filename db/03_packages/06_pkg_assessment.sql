-- PKG_ASSESSMENT: the needs profile of every household (VULNERABILITY_ASSESSMENT).
-- Every metric is defined in docs/metrics.md; every limit is read from SCENARIO_PARAMETER,
-- so changing a limit there and running assess_households again changes the result.

CREATE OR REPLACE PACKAGE pkg_assessment AS
  -- A default rule limit (scenario_id IS NULL). Raises -20020 when it is missing.
  FUNCTION param (p_name VARCHAR2) RETURN NUMBER;

  -- Recompute the assessment of all households (ANALYST or ADMIN).
  PROCEDURE assess_households;
END pkg_assessment;
/

CREATE OR REPLACE PACKAGE BODY pkg_assessment AS

  FUNCTION param (p_name VARCHAR2) RETURN NUMBER IS
    l_value scenario_parameter.param_value%TYPE;
  BEGIN
    SELECT param_value INTO l_value
      FROM scenario_parameter
     WHERE param_name = UPPER(p_name) AND scenario_id IS NULL;
    RETURN l_value;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_errors.raise_error(pkg_errors.c_missing_parameter, UPPER(p_name));
  END param;

  PROCEDURE assess_households IS
    -- limits (docs/metrics.md says where each one comes from)
    l_water_min   NUMBER := param('WATER_GAP_MINUTES');          -- 30: JMP basic water service
    l_health_min  NUMBER := param('HEALTH_GAP_MINUTES');         -- 60 (assumption)
    l_cat_share   NUMBER := param('CATASTROPHIC_HEALTH_SHARE');  -- 0.10: WHO SDG 3.8.2
    l_contrib_pp  NUMBER := param('MUTUELLE_CONTRIBUTION_PP');   -- 3000 RWF (assumption)
    l_food_line   NUMBER := param('FOOD_POVERTY_LINE_AE');       -- 356432 RWF: NISR EICV7
    l_rows        PLS_INTEGER;
    l_review      PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN');

    DELETE FROM vulnerability_assessment;

    -- One set-based INSERT ... SELECT for 15,054 households: the database does the work in
    -- one statement (no row-by-row loop is needed, and no row can be forgotten).
    INSERT INTO vulnerability_assessment
      (household_id, poor_flag, health_gap, water_gap, sanitation_gap, need_score,
       health_spend_rwf, capacity_to_pay_rwf, affordability_ratio, is_catastrophic, needs_review)
    WITH nearest_health AS (       -- minutes to the nearest hospital, health centre or health post
      SELECT s.household_id, MIN(s.minutes_to_service) AS minutes
        FROM service_access s
        JOIN service_category c ON c.service_category_id = s.service_category_id
       WHERE c.service_group = 'HEALTH'
       GROUP BY s.household_id
    ), out_of_pocket AS (          -- health spending without item 71, the insurance premium (WHO)
      SELECT household_id, SUM(amount_rwf) AS amount
        FROM household_expenditure
       WHERE category = 'HEALTH' AND item_code <> 71
       GROUP BY household_id
    ), flags AS (
      SELECT h.household_id, h.consumption, h.hh_size, h.is_outlier, nh.minutes AS health_minutes,
             CASE WHEN h.poverty_status IN ('EXTREME_POOR', 'POOR') THEN 1 ELSE 0 END AS poor_flag,
             CASE WHEN nh.minutes > l_health_min THEN 1 ELSE 0 END AS health_gap,
             -- D8 (JMP basic): improved source AND at most 30 minutes; piped into the dwelling
             -- or compound (1, 2) is on the premises = 0 minutes; a missing time elsewhere = gap
             CASE WHEN h.water_source IS NULL
                    OR h.water_source NOT IN (1, 2, 3, 4, 5, 6, 8, 10, 11) THEN 1
                  WHEN h.water_source IN (1, 2) THEN 0
                  WHEN h.water_minutes IS NULL OR h.water_minutes > l_water_min THEN 1
                  ELSE 0 END AS water_gap,
             -- D9 (JMP improved sanitation): flush/pour flush, VIP, pit with slab, composting
             CASE WHEN h.toilet_type IN (1, 2, 3, 4, 5, 6) THEN 0 ELSE 1 END AS sanitation_gap,
             NVL(op.amount, 0) AS health_spend,
             -- D11: capacity to pay = what is left after basic food needs
             (h.real_cons_ae - l_food_line) * h.adult_equiv AS capacity
        FROM household h
        LEFT JOIN nearest_health nh ON nh.household_id = h.household_id
        LEFT JOIN out_of_pocket  op ON op.household_id = h.household_id
    )
    SELECT household_id, poor_flag, health_gap, water_gap, sanitation_gap,
           -- neutral need score: the three needs with equal weight (scenarios use their own)
           ROUND((poor_flag + health_gap + GREATEST(water_gap, sanitation_gap)) / 3, 4),
           health_spend,
           ROUND(capacity, 2),
           -- contribution / capacity to pay; no ratio when nothing is left after food
           -- (capped at 9999.9999, the column's limit, for a capacity of a few francs)
           CASE WHEN capacity > 0 THEN LEAST(ROUND(l_contrib_pp * hh_size / capacity, 4), 9999.9999) END,
           CASE WHEN health_spend > l_cat_share * consumption THEN 'Y' ELSE 'N' END,
           -- D10: no health time at all, a consumption outlier or no real consumption: check by hand
           CASE WHEN health_minutes IS NULL OR is_outlier = 'Y' OR capacity IS NULL THEN 'Y' ELSE 'N' END
      FROM flags;
    l_rows := SQL%ROWCOUNT;

    SELECT COUNT(*) INTO l_review FROM vulnerability_assessment WHERE needs_review = 'Y';
    pkg_audit.log_action('ASSESSMENT_RUN', 'VULNERABILITY_ASSESSMENT', NULL, NULL,
                         l_rows || ' households, ' || l_review || ' need review');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Assessed ' || l_rows || ' households (' || l_review || ' need review).');
  END assess_households;

END pkg_assessment;
/
SHOW ERRORS PACKAGE BODY pkg_assessment
