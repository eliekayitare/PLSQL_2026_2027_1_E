-- PKG_SCENARIO (Q2): policy scenarios that split a budget between the 30 districts and the
-- three service groups, with an approval workflow:
--
--   create -> (update) -> allocate -> submit -> approve (another analyst)  = locked
--                                            -> reject
--   any submitted, approved or rejected scenario -> new_version -> a new DRAFT copy
--
-- R5: only an active ANALYST may create, change or approve (pkg_security.require_role).
-- R6: only a DRAFT can change; SUBMITTED and APPROVED are locked (-20106).
-- R3: the allocations never add up to more than the budget (-20103).
-- Four-eyes: nobody approves their own scenario (-20023, and the table CHECK behind it).
-- Phase 5: triggers T1, T2, T4 enforce the same rules for SQL typed outside this package.
-- Only purge_scenario (ADMIN) may delete a locked scenario; while it runs, a private flag
-- tells the triggers to let its deletes through. Nothing outside this body can set it.
-- The allocation formula (D12) is in docs/metrics.md.

CREATE OR REPLACE PACKAGE pkg_scenario AS
  c_program_code CONSTANT VARCHAR2(30) := 'DISTRICT_SERVICES';

  -- Shares: health + education + water = 1. Weights: poor + health gap + WASH gap = 1.
  -- Budget in whole francs above 0. Values are fractions: 0.30 means 30 %.
  PROCEDURE create_scenario (p_name            VARCHAR2,
                             p_budget          NUMBER,
                             p_share_health    NUMBER,
                             p_share_education NUMBER,
                             p_share_water     NUMBER,
                             p_weight_poor     NUMBER,
                             p_weight_health   NUMBER,
                             p_weight_water    NUMBER,
                             p_scenario_id     OUT NUMBER);

  -- Change a DRAFT; its old allocation is removed (it no longer matches).
  PROCEDURE update_scenario (p_scenario_id     NUMBER,
                             p_budget          NUMBER,
                             p_share_health    NUMBER,
                             p_share_education NUMBER,
                             p_share_water     NUMBER,
                             p_weight_poor     NUMBER,
                             p_weight_health   NUMBER,
                             p_weight_water    NUMBER);

  -- Split the budget of a DRAFT: 30 districts x 3 groups = 90 amounts that add up
  -- to the budget exactly, to the franc (largest-remainder rounding).
  PROCEDURE allocate (p_scenario_id NUMBER);

  PROCEDURE submit   (p_scenario_id NUMBER);
  PROCEDURE approve  (p_scenario_id NUMBER);
  PROCEDURE reject   (p_scenario_id NUMBER, p_reason VARCHAR2);

  -- A DRAFT copy of a submitted, approved or rejected scenario (same name, next version).
  PROCEDURE new_version (p_scenario_id NUMBER, p_new_id OUT NUMBER);

  -- ADMIN only: deletes a scenario of any status with its allocations and alerts (test data,
  -- a mistake). An APPROVED scenario gives its money back to the programme (trigger T4).
  -- A scenario with newer versions must wait until they are purged (their parent_id).
  PROCEDURE purge_scenario (p_scenario_id NUMBER);

  -- Read by triggers T1 and T2: TRUE only while purge_scenario is running in this session.
  FUNCTION is_purging RETURN BOOLEAN;
END pkg_scenario;
/

CREATE OR REPLACE PACKAGE BODY pkg_scenario AS

  c_groups CONSTANT PLS_INTEGER := 3;

  -- Private (declared in the body, not the spec): only purge_scenario can change it.
  g_purging BOOLEAN := FALSE;

  FUNCTION is_purging RETURN BOOLEAN IS
  BEGIN
    RETURN g_purging;
  END is_purging;

  -- Read a scenario and LOCK its row (FOR UPDATE): if two analysts act on the same
  -- scenario at once, the second waits until the first commits, then sees the new status.
  FUNCTION lock_scenario (p_scenario_id NUMBER) RETURN policy_scenario%ROWTYPE IS
    l_row policy_scenario%ROWTYPE;
  BEGIN
    SELECT * INTO l_row FROM policy_scenario WHERE scenario_id = p_scenario_id FOR UPDATE;
    RETURN l_row;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario, 'scenario ' || p_scenario_id || ' not found');
  END lock_scenario;

  -- R6: only a DRAFT may change
  PROCEDURE require_draft (p_row policy_scenario%ROWTYPE) IS
  BEGIN
    IF p_row.status <> 'DRAFT' THEN
      pkg_errors.raise_error(pkg_errors.c_scenario_locked,
        'scenario ' || p_row.scenario_id || ' is ' || p_row.status);
    END IF;
  END require_draft;

  PROCEDURE require_status (p_row policy_scenario%ROWTYPE, p_status VARCHAR2, p_step VARCHAR2) IS
  BEGIN
    IF p_row.status <> p_status THEN
      pkg_errors.raise_error(pkg_errors.c_wrong_status,
        p_step || ' needs status ' || p_status || '; scenario ' || p_row.scenario_id || ' is ' || p_row.status);
    END IF;
  END require_status;

  -- Friendly checks BEFORE the table constraints, so the user gets one clear message.
  PROCEDURE validate (p_budget NUMBER, p_sh NUMBER, p_se NUMBER, p_sw NUMBER,
                      p_wp NUMBER, p_wh NUMBER, p_ww NUMBER) IS
    PROCEDURE check_fraction (p_value NUMBER, p_label VARCHAR2) IS
    BEGIN
      IF p_value IS NULL OR p_value NOT BETWEEN 0 AND 1 OR p_value <> ROUND(p_value, 4) THEN
        pkg_errors.raise_error(pkg_errors.c_bad_scenario,
          p_label || ' must be between 0 and 1 with at most 4 decimals');
      END IF;
    END check_fraction;
  BEGIN
    IF p_budget IS NULL OR p_budget <= 0 OR p_budget <> TRUNC(p_budget) OR p_budget >= 1E14 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario, 'budget must be whole francs above 0');
    END IF;
    check_fraction(p_sh, 'health share');   check_fraction(p_se, 'education share');
    check_fraction(p_sw, 'water share');    check_fraction(p_wp, 'poverty weight');
    check_fraction(p_wh, 'health weight');  check_fraction(p_ww, 'water weight');
    IF p_sh + p_se + p_sw <> 1 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario,
        'the three shares add up to ' || (p_sh + p_se + p_sw) || ', not 1');
    END IF;
    IF p_wp + p_wh + p_ww <> 1 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario,
        'the three weights add up to ' || (p_wp + p_wh + p_ww) || ', not 1');
    END IF;
  END validate;

  FUNCTION describe (p_row policy_scenario%ROWTYPE) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'budget ' || p_row.total_budget
        || ' shares H/E/W ' || p_row.share_health || '/' || p_row.share_education || '/' || p_row.share_water
        || ' weights P/H/W ' || p_row.weight_poor || '/' || p_row.weight_health || '/' || p_row.weight_water;
  END describe;

  ----------------------------------------------------------------------------------------
  PROCEDURE create_scenario (p_name VARCHAR2, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER,
                             p_scenario_id OUT NUMBER) IS
    l_program_id government_program.program_id%TYPE;
    l_row        policy_scenario%ROWTYPE;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    IF TRIM(p_name) IS NULL OR LENGTH(TRIM(p_name)) > 80 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario, 'name must be 1 to 80 characters');
    END IF;
    validate(p_budget, p_share_health, p_share_education, p_share_water,
             p_weight_poor, p_weight_health, p_weight_water);

    SELECT program_id INTO l_program_id FROM government_program WHERE code = c_program_code;

    INSERT INTO policy_scenario
      (program_id, name, version_no, status, total_budget,
       share_health, share_education, share_water, weight_poor, weight_health, weight_water, created_by)
    VALUES
      (l_program_id, TRIM(p_name), 1, 'DRAFT', p_budget,
       p_share_health, p_share_education, p_share_water, p_weight_poor, p_weight_health, p_weight_water,
       pkg_security.current_user_id)
    RETURNING scenario_id INTO p_scenario_id;

    l_row := lock_scenario(p_scenario_id);
    pkg_audit.log_action('SCENARIO_CREATE', 'POLICY_SCENARIO', p_scenario_id, NULL,
                         TRIM(p_name) || ' v1: ' || describe(l_row));
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN       -- uq_policy_scenario (name, version_no)
      ROLLBACK;
      pkg_errors.raise_error(pkg_errors.c_bad_scenario,
        'a scenario named "' || TRIM(p_name) || '" exists; use another name or new_version');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END create_scenario;

  ----------------------------------------------------------------------------------------
  PROCEDURE update_scenario (p_scenario_id NUMBER, p_budget NUMBER,
                             p_share_health NUMBER, p_share_education NUMBER, p_share_water NUMBER,
                             p_weight_poor NUMBER, p_weight_health NUMBER, p_weight_water NUMBER) IS
    l_old policy_scenario%ROWTYPE;
    l_new policy_scenario%ROWTYPE;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_old := lock_scenario(p_scenario_id);
    require_draft(l_old);                                                    -- R6
    validate(p_budget, p_share_health, p_share_education, p_share_water,
             p_weight_poor, p_weight_health, p_weight_water);

    DELETE FROM scenario_allocation WHERE scenario_id = p_scenario_id;      -- out of date now
    UPDATE policy_scenario
       SET total_budget = p_budget,
           share_health = p_share_health, share_education = p_share_education, share_water = p_share_water,
           weight_poor  = p_weight_poor,  weight_health   = p_weight_health,   weight_water = p_weight_water
     WHERE scenario_id = p_scenario_id;

    l_new := lock_scenario(p_scenario_id);
    pkg_audit.log_action('SCENARIO_UPDATE', 'POLICY_SCENARIO', p_scenario_id,
                         describe(l_old), describe(l_new));
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END update_scenario;

  ----------------------------------------------------------------------------------------
  PROCEDURE allocate (p_scenario_id NUMBER) IS
    l_row      policy_scenario%ROWTYPE;
    l_assessed PLS_INTEGER;
    l_cells    PLS_INTEGER;
    l_total    NUMBER;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_row := lock_scenario(p_scenario_id);
    require_draft(l_row);                                                    -- R6

    SELECT COUNT(*) INTO l_assessed FROM vulnerability_assessment;
    IF l_assessed = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_no_assessment);
    END IF;

    DELETE FROM scenario_allocation WHERE scenario_id = p_scenario_id;

    -- D12. Two rounding steps, both "largest remainder" (Hamilton's method):
    --   1. budget -> 3 groups:      amount_g = budget x share_g
    --   2. group  -> 30 districts:  amount_dg = amount_g x need_share_d
    -- Each step rounds every exact amount DOWN to a franc, then gives the francs that are
    -- left over, one each, to the amounts that lost the largest fraction. So each group gets
    -- exactly its share and the 90 amounts add up to the budget exactly.
    INSERT INTO scenario_allocation (scenario_id, location_id, service_group, need_share, amount_rwf)
    WITH grp AS (
      SELECT 'HEALTH'    AS service_group, l_row.total_budget * l_row.share_health    AS exact FROM dual UNION ALL
      SELECT 'EDUCATION',                  l_row.total_budget * l_row.share_education          FROM dual UNION ALL
      SELECT 'WATER',                      l_row.total_budget * l_row.share_water              FROM dual
    ), grp_ranked AS (
      SELECT service_group, FLOOR(exact) AS base,
             l_row.total_budget - SUM(FLOOR(exact)) OVER () AS francs_left,
             ROW_NUMBER() OVER (ORDER BY exact - FLOOR(exact) DESC, service_group) AS rn
        FROM grp
    ), grp_amount AS (
      SELECT service_group, base + CASE WHEN rn <= francs_left THEN 1 ELSE 0 END AS amount
        FROM grp_ranked
    ), need AS (                  -- people with each need, per district (population-weighted)
      SELECT h.location_id,
             SUM(h.weight * h.hh_size * v.poor_flag)                           AS poor,
             SUM(h.weight * h.hh_size * v.health_gap)                          AS health,
             SUM(h.weight * h.hh_size * GREATEST(v.water_gap, v.sanitation_gap)) AS wash
        FROM household h
        JOIN vulnerability_assessment v ON v.household_id = h.household_id
       GROUP BY h.location_id
    ), need_share AS (            -- the district's share of each need, weighted; adds up to 1
      SELECT location_id,
               l_row.weight_poor   * poor   / SUM(poor)   OVER ()
             + l_row.weight_health * health / SUM(health) OVER ()
             + l_row.weight_water  * wash   / SUM(wash)   OVER () AS district_share
        FROM need
    ), cell AS (
      SELECT n.location_id, g.service_group, n.district_share, g.amount AS group_amount,
             g.amount * n.district_share AS exact
        FROM need_share n CROSS JOIN grp_amount g
    ), cell_ranked AS (
      SELECT location_id, service_group, district_share, FLOOR(exact) AS base,
             group_amount - SUM(FLOOR(exact)) OVER (PARTITION BY service_group) AS francs_left,
             ROW_NUMBER() OVER (PARTITION BY service_group
                                ORDER BY exact - FLOOR(exact) DESC, location_id) AS rn
        FROM cell
    )
    SELECT p_scenario_id, location_id, service_group, ROUND(district_share, 8),
           base + CASE WHEN rn <= francs_left THEN 1 ELSE 0 END
      FROM cell_ranked;
    l_cells := SQL%ROWCOUNT;

    -- R3, and the promise "to the franc": checked, not assumed
    SELECT SUM(amount_rwf) INTO l_total FROM scenario_allocation WHERE scenario_id = p_scenario_id;
    IF l_total > l_row.total_budget THEN
      pkg_errors.raise_error(pkg_errors.c_budget_exceeded,
        'allocated ' || l_total || ' of ' || l_row.total_budget);
    ELSIF l_total <> l_row.total_budget THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario,
        'allocation adds up to ' || l_total || ', not ' || l_row.total_budget);
    END IF;

    pkg_audit.log_action('SCENARIO_ALLOCATE', 'SCENARIO_ALLOCATION', p_scenario_id, NULL,
                         l_cells || ' amounts, total ' || l_total);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END allocate;

  ----------------------------------------------------------------------------------------
  PROCEDURE submit (p_scenario_id NUMBER) IS
    l_row   policy_scenario%ROWTYPE;
    l_cells PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_row := lock_scenario(p_scenario_id);
    require_status(l_row, 'DRAFT', 'submit');

    SELECT COUNT(*) INTO l_cells FROM scenario_allocation WHERE scenario_id = p_scenario_id;
    IF l_cells = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_wrong_status,
        'scenario ' || p_scenario_id || ' has no allocation; run allocate first');
    END IF;

    UPDATE policy_scenario SET status = 'SUBMITTED' WHERE scenario_id = p_scenario_id;
    pkg_audit.log_action('SCENARIO_SUBMIT', 'POLICY_SCENARIO', p_scenario_id, 'DRAFT', 'SUBMITTED');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END submit;

  ----------------------------------------------------------------------------------------
  PROCEDURE approve (p_scenario_id NUMBER) IS
    l_row policy_scenario%ROWTYPE;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_row := lock_scenario(p_scenario_id);
    require_status(l_row, 'SUBMITTED', 'approve');
    IF l_row.created_by = pkg_security.current_user_id THEN                 -- four-eyes
      pkg_audit.log_action('ACCESS_DENIED', 'POLICY_SCENARIO', p_scenario_id, NULL,
                           'tried to approve own scenario');
      pkg_errors.raise_error(pkg_errors.c_own_approval, 'scenario ' || p_scenario_id);
    END IF;

    UPDATE policy_scenario
       SET status = 'APPROVED', approved_by = pkg_security.current_user_id, approved_at = SYSTIMESTAMP
     WHERE scenario_id = p_scenario_id;
    pkg_audit.log_action('SCENARIO_APPROVE', 'POLICY_SCENARIO', p_scenario_id, 'SUBMITTED', 'APPROVED');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END approve;

  ----------------------------------------------------------------------------------------
  PROCEDURE reject (p_scenario_id NUMBER, p_reason VARCHAR2) IS
    l_row policy_scenario%ROWTYPE;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_row := lock_scenario(p_scenario_id);
    require_status(l_row, 'SUBMITTED', 'reject');
    IF TRIM(p_reason) IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario, 'a reason is required to reject');
    END IF;

    UPDATE policy_scenario SET status = 'REJECTED' WHERE scenario_id = p_scenario_id;
    pkg_audit.log_action('SCENARIO_REJECT', 'POLICY_SCENARIO', p_scenario_id, 'SUBMITTED',
                         SUBSTR('REJECTED: ' || TRIM(p_reason), 1, 4000));
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END reject;

  ----------------------------------------------------------------------------------------
  PROCEDURE new_version (p_scenario_id NUMBER, p_new_id OUT NUMBER) IS
    l_row     policy_scenario%ROWTYPE;
    l_version policy_scenario.version_no%TYPE;
  BEGIN
    pkg_security.require_role('ANALYST');                                    -- R5
    l_row := lock_scenario(p_scenario_id);
    IF l_row.status = 'DRAFT' THEN
      pkg_errors.raise_error(pkg_errors.c_wrong_status,
        'scenario ' || p_scenario_id || ' is still a DRAFT: change it with update_scenario');
    END IF;

    -- next number among ALL versions of this name (v1 -> v2 -> v3, even from an old one)
    SELECT MAX(version_no) + 1 INTO l_version FROM policy_scenario WHERE name = l_row.name;

    INSERT INTO policy_scenario
      (program_id, name, version_no, parent_id, status, total_budget,
       share_health, share_education, share_water, weight_poor, weight_health, weight_water, created_by)
    VALUES
      (l_row.program_id, l_row.name, l_version, l_row.scenario_id, 'DRAFT', l_row.total_budget,
       l_row.share_health, l_row.share_education, l_row.share_water,
       l_row.weight_poor, l_row.weight_health, l_row.weight_water,
       pkg_security.current_user_id)
    RETURNING scenario_id INTO p_new_id;

    pkg_audit.log_action('SCENARIO_VERSION', 'POLICY_SCENARIO', p_new_id,
                         'from scenario ' || p_scenario_id || ' v' || l_row.version_no,
                         l_row.name || ' v' || l_version || ' (DRAFT)');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;   -- undo this unit of work and release the row lock; then report the error
      RAISE;
  END new_version;

  ----------------------------------------------------------------------------------------
  PROCEDURE purge_scenario (p_scenario_id NUMBER) IS
    l_row      policy_scenario%ROWTYPE;
    l_children PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ADMIN');
    l_row := lock_scenario(p_scenario_id);
    SELECT COUNT(*) INTO l_children FROM policy_scenario WHERE parent_id = p_scenario_id;
    IF l_children > 0 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_scenario,
        'scenario ' || p_scenario_id || ' has newer versions: purge them first');
    END IF;

    g_purging := TRUE;
    DELETE FROM alert               WHERE scenario_id = p_scenario_id;
    DELETE FROM scenario_parameter  WHERE scenario_id = p_scenario_id;
    DELETE FROM scenario_allocation WHERE scenario_id = p_scenario_id;
    DELETE FROM policy_scenario     WHERE scenario_id = p_scenario_id;   -- T4 returns approved money
    g_purging := FALSE;

    pkg_audit.log_action('SCENARIO_PURGE', 'POLICY_SCENARIO', p_scenario_id,
                         l_row.name || ' v' || l_row.version_no || ' ' || l_row.status || ', ' || describe(l_row),
                         'deleted');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      g_purging := FALSE;   -- never leave the door open after an error
      ROLLBACK;
      RAISE;
  END purge_scenario;

END pkg_scenario;
/
SHOW ERRORS PACKAGE BODY pkg_scenario
