-- PKG_MUTUELLE (Q3): Mutuelle de Sante simulator. "If the contribution per person is X for
-- each consumption quintile, and the government offers up to S per household, how many
-- households are priced out, how many does the subsidy bring in, what does it cost, and
-- what do households still pay?"
--
-- A simulation is a "what if": it stores nothing (only one audit row), so it costs nothing
-- to try many. It is a PIPELINED table function, used directly in SQL:
--   SELECT * FROM TABLE(pkg_mutuelle.simulate(p_q1 => 0, p_max_subsidy => 20000));
-- R4: the subsidy per household cannot exceed MAX_SUBSIDY_PER_HH (-20104).
-- Definitions: docs/metrics.md (capacity to pay: D11).

CREATE OR REPLACE PACKAGE pkg_mutuelle AS
  -- one result row per district; all counts are weighted (households in Rwanda)
  TYPE t_result IS RECORD (
    district_id         NUMBER,
    district            VARCHAR2(60),
    sample_households   NUMBER,
    households          NUMBER,
    priced_out          NUMBER,   -- contribution above what the household can pay
    covered_by_subsidy  NUMBER,   -- priced out, but the subsidy closes the gap
    still_priced_out    NUMBER,   -- the gap is larger than the subsidy offered
    subsidy_cost_rwf    NUMBER,   -- per year
    revenue_rwf         NUMBER    -- what enrolled households pay per year
  );
  TYPE t_results IS TABLE OF t_result;

  -- p_q1 .. p_q5: contribution per person per year for consumption quintiles 1 (poorest)
  --   to 5; NULL = MUTUELLE_CONTRIBUTION_PP.
  -- p_max_subsidy: the most the government pays for one household; NULL = MAX_SUBSIDY_PER_HH.
  -- Allowed for ANALYST and BUDGET_OFFICER.
  FUNCTION simulate (p_q1          NUMBER DEFAULT NULL,
                     p_q2          NUMBER DEFAULT NULL,
                     p_q3          NUMBER DEFAULT NULL,
                     p_q4          NUMBER DEFAULT NULL,
                     p_q5          NUMBER DEFAULT NULL,
                     p_max_subsidy NUMBER DEFAULT NULL) RETURN t_results PIPELINED;
END pkg_mutuelle;
/

CREATE OR REPLACE PACKAGE BODY pkg_mutuelle AS

  -- whole francs, from 0 up to a sane limit; NULL is not allowed here (defaults are applied first)
  PROCEDURE check_amount (p_value NUMBER, p_label VARCHAR2) IS
  BEGIN
    IF p_value IS NULL OR p_value < 0 OR p_value <> TRUNC(p_value) OR p_value > 10000000 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation,
        p_label || ' must be whole francs from 0 to 10,000,000');
    END IF;
  END check_amount;

  FUNCTION simulate (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL, p_q3 NUMBER DEFAULT NULL,
                     p_q4 NUMBER DEFAULT NULL, p_q5 NUMBER DEFAULT NULL,
                     p_max_subsidy NUMBER DEFAULT NULL) RETURN t_results PIPELINED IS
    l_default   NUMBER := pkg_assessment.param('MUTUELLE_CONTRIBUTION_PP');
    l_cap       NUMBER := pkg_assessment.param('MAX_SUBSIDY_PER_HH');
    l_threshold NUMBER := pkg_assessment.param('AFFORDABILITY_THRESHOLD');
    l_q1 NUMBER := NVL(p_q1, l_default);
    l_q2 NUMBER := NVL(p_q2, l_default);
    l_q3 NUMBER := NVL(p_q3, l_default);
    l_q4 NUMBER := NVL(p_q4, l_default);
    l_q5 NUMBER := NVL(p_q5, l_default);
    l_subsidy NUMBER := NVL(p_max_subsidy, l_cap);
    l_row     t_result;
  BEGIN
    pkg_security.require_role('ANALYST,BUDGET_OFFICER');
    check_amount(l_q1, 'quintile 1 contribution');  check_amount(l_q2, 'quintile 2 contribution');
    check_amount(l_q3, 'quintile 3 contribution');  check_amount(l_q4, 'quintile 4 contribution');
    check_amount(l_q5, 'quintile 5 contribution');  check_amount(l_subsidy, 'subsidy per household');
    IF l_subsidy > l_cap THEN                                                -- R4
      pkg_errors.raise_error(pkg_errors.c_subsidy_too_high,
        'asked ' || l_subsidy || ' RWF, the maximum is ' || l_cap || ' RWF per household');
    END IF;

    -- one audit row per simulation (autonomous, so allowed while a query is running)
    pkg_audit.log_action('MUTUELLE_SIMULATION', NULL, NULL, NULL,
      'per person Q1-Q5 ' || l_q1 || '/' || l_q2 || '/' || l_q3 || '/' || l_q4 || '/' || l_q5
      || ', subsidy up to ' || l_subsidy || ' per household');

    FOR r IN (
      WITH per_household AS (
        SELECT h.location_id, h.weight,
               h.hh_size * CASE h.quintile WHEN 1 THEN l_q1 WHEN 2 THEN l_q2 WHEN 3 THEN l_q3
                                           WHEN 4 THEN l_q4 ELSE l_q5 END    AS contribution,
               -- what the household can pay: the threshold share of its capacity to pay
               -- (nothing when it is below the food poverty line)
               l_threshold * GREATEST(v.capacity_to_pay_rwf, 0)              AS can_pay
          FROM household h
          JOIN vulnerability_assessment v ON v.household_id = h.household_id
         WHERE v.capacity_to_pay_rwf IS NOT NULL
      ), with_gap AS (
        SELECT location_id, weight, contribution,
               GREATEST(contribution - can_pay, 0) AS gap   -- what the household cannot pay
          FROM per_household
      )
      SELECT d.location_id, d.name, COUNT(*) AS sample_households,
             SUM(g.weight)                                                         AS households,
             SUM(CASE WHEN g.gap > 0 THEN g.weight ELSE 0 END)                     AS priced_out,
             SUM(CASE WHEN g.gap > 0 AND g.gap <= l_subsidy THEN g.weight ELSE 0 END) AS covered,
             SUM(CASE WHEN g.gap > l_subsidy THEN g.weight ELSE 0 END)             AS still_out,
             -- the government pays exactly the gap of each household it brings in
             SUM(CASE WHEN g.gap > 0 AND g.gap <= l_subsidy THEN g.weight * g.gap ELSE 0 END) AS cost,
             -- every enrolled household pays its contribution minus the subsidy;
             -- a household still priced out does not enrol and pays nothing
             SUM(CASE WHEN g.gap <= l_subsidy THEN g.weight * (g.contribution - g.gap) ELSE 0 END) AS revenue
        FROM with_gap g
        JOIN location d ON d.location_id = g.location_id
       GROUP BY d.location_id, d.name
       ORDER BY d.name
    ) LOOP
      l_row.district_id        := r.location_id;
      l_row.district           := r.name;
      l_row.sample_households  := r.sample_households;
      l_row.households         := ROUND(r.households);
      l_row.priced_out         := ROUND(r.priced_out);
      l_row.covered_by_subsidy := ROUND(r.covered);
      l_row.still_priced_out   := ROUND(r.still_out);
      l_row.subsidy_cost_rwf   := ROUND(r.cost);
      l_row.revenue_rwf        := ROUND(r.revenue);
      PIPE ROW (l_row);          -- hand this row to the query now, then continue
    END LOOP;
    RETURN;
  END simulate;

END pkg_mutuelle;
/
SHOW ERRORS PACKAGE BODY pkg_mutuelle
