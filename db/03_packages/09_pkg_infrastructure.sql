-- PKG_INFRASTRUCTURE (Q4, second half): with a fixed budget, which districts do we connect first?
--
-- A "project" = connect the unserved households of one district to one service (water or
-- electricity). 30 districts x 2 services = 60 projects. Its cost = unserved households x
-- cost per connection (SERVICE_COST, D13: minimum fees, assumptions). Its value = the POOR
-- households it reaches. (With one flat price, households per franc is the same in every
-- district, so it cannot rank anything; poor households per franc can.)
--
-- Greedy = fractional knapsack: take the projects in order of poor households per franc,
-- fund each one fully while the money lasts, fund the next one partly with what is left,
-- then stop. For this problem (projects can be funded in part) greedy is optimal.
-- Like the Mutuelle simulator, it is a pipelined "what if" that stores nothing.

CREATE OR REPLACE PACKAGE pkg_infrastructure AS
  TYPE t_result IS RECORD (
    priority             NUMBER,         -- 1 = funded first
    district_id          NUMBER,
    district             VARCHAR2(60),
    service              VARCHAR2(11),   -- WATER or ELECTRICITY
    unserved_households  NUMBER,
    poor_unserved        NUMBER,
    unit_cost_rwf        NUMBER,
    poor_per_million_rwf NUMBER,         -- the ranking value, per million RWF for readability
    full_cost_rwf        NUMBER,
    funded_households    NUMBER,
    funded_cost_rwf      NUMBER,
    poor_reached         NUMBER,
    budget_left_rwf      NUMBER,         -- after this project
    status               VARCHAR2(10)    -- FUNDED, PARTIAL or NOT_FUNDED
  );
  TYPE t_results IS TABLE OF t_result;

  -- p_service: WATER, ELECTRICITY or BOTH. ANALYST or BUDGET_OFFICER.
  FUNCTION rank_connections (p_budget  NUMBER,
                             p_service VARCHAR2 DEFAULT 'BOTH') RETURN t_results PIPELINED;
END pkg_infrastructure;
/

CREATE OR REPLACE PACKAGE BODY pkg_infrastructure AS

  -- the cost per connection valid today (the latest valid_from that is not in the future)
  FUNCTION unit_cost (p_category_code VARCHAR2) RETURN NUMBER IS
    l_amount service_cost.amount_rwf%TYPE;
  BEGIN
    SELECT s.amount_rwf INTO l_amount
      FROM service_cost s
      JOIN service_category c ON c.service_category_id = s.service_category_id
     WHERE c.code = p_category_code AND s.cost_type = 'PER_CONNECTION' AND s.valid_from <= SYSDATE
     ORDER BY s.valid_from DESC
     FETCH FIRST 1 ROW ONLY;
    RETURN l_amount;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation,
        'no PER_CONNECTION cost for ' || p_category_code || ' in SERVICE_COST');
  END unit_cost;

  FUNCTION rank_connections (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH')
    RETURN t_results PIPELINED IS
    l_service  VARCHAR2(11) := UPPER(TRIM(p_service));
    l_water    NUMBER;
    l_grid     NUMBER;
    l_left     NUMBER := p_budget;     -- the running budget: why this is a loop, not one SELECT
    l_priority PLS_INTEGER := 0;
    l_row      t_result;
  BEGIN
    pkg_security.require_role('ANALYST,BUDGET_OFFICER');
    IF p_budget IS NULL OR p_budget <= 0 OR p_budget <> TRUNC(p_budget) OR p_budget >= 1E14 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation, 'budget must be whole francs above 0');
    END IF;
    IF l_service IS NULL OR l_service NOT IN ('WATER', 'ELECTRICITY', 'BOTH') THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation, 'service must be WATER, ELECTRICITY or BOTH');
    END IF;
    l_water := unit_cost('DRINKING_WATER');
    l_grid  := unit_cost('GRID_ELECTRICITY');

    pkg_audit.log_action('CONNECTION_RANKING', NULL, NULL, NULL,
      'budget ' || p_budget || ', service ' || l_service
      || ', cost per connection water ' || l_water || ' electricity ' || l_grid);

    FOR p IN (
      SELECT district_id, district, service, unserved, poor, cost
        FROM (SELECT district_id, district, 'WATER' AS service,
                     no_water_households AS unserved, no_water_poor AS poor, l_water AS cost
                FROM v_infrastructure_gap
               WHERE l_service IN ('WATER', 'BOTH')
              UNION ALL
              SELECT district_id, district, 'ELECTRICITY',
                     no_grid_households, no_grid_poor, l_grid
                FROM v_infrastructure_gap
               WHERE l_service IN ('ELECTRICITY', 'BOTH'))
       WHERE unserved > 0
       -- poor households reached per franc, best first; ties by district, then service
       ORDER BY poor / (unserved * cost) DESC, district_id, service
    ) LOOP
      l_priority := l_priority + 1;
      l_row.priority             := l_priority;
      l_row.district_id          := p.district_id;
      l_row.district             := p.district;
      l_row.service              := p.service;
      l_row.unserved_households  := p.unserved;
      l_row.poor_unserved        := p.poor;
      l_row.unit_cost_rwf        := p.cost;
      l_row.poor_per_million_rwf := ROUND(1E6 * p.poor / (p.unserved * p.cost), 2);
      l_row.full_cost_rwf        := p.unserved * p.cost;

      IF l_left >= l_row.full_cost_rwf THEN            -- the whole project fits
        l_row.funded_households := p.unserved;
        l_row.status            := 'FUNDED';
      ELSIF l_left >= p.cost THEN                      -- part of it: as many connections as fit
        l_row.funded_households := FLOOR(l_left / p.cost);
        l_row.status            := 'PARTIAL';
      ELSE                                             -- not even one connection left
        l_row.funded_households := 0;
        l_row.status            := 'NOT_FUNDED';
      END IF;

      l_row.funded_cost_rwf := l_row.funded_households * p.cost;
      -- poor households reached, in proportion when a project is funded in part
      l_row.poor_reached    := ROUND(p.poor * l_row.funded_households / p.unserved);
      l_left                := l_left - l_row.funded_cost_rwf;
      l_row.budget_left_rwf := l_left;
      PIPE ROW (l_row);
    END LOOP;
    RETURN;
  END rank_connections;

END pkg_infrastructure;
/
SHOW ERRORS PACKAGE BODY pkg_infrastructure
