-- PKG_REPORTS (phase 7): every READ an interface may do, as a cursor (SYS_REFCURSOR).
--
-- Why here, in URUGO? Decision D20: the interface schema URUGO_API has no table grants,
-- only EXECUTE on packages. This package runs with its owner's rights (URUGO), so it can read
-- the tables; it hands the RESULT to the caller as an open cursor, never the table itself.
-- The same cursors feed both interfaces: Option B prints them (pkg_uhis_cli), Electron shows
-- them in tables. Each query exists once.
--
-- Every function checks first: logged in, ACTIVE, allowed role (pkg_security.require_role).
-- A DISTRICT_OFFICER sees only their own district (the filter is set from the session, never
-- from a parameter the caller could change).
--
-- Roles:  all five             district need, support, forecast, alerts, allocation lines
--         analyst/budget/admin/auditor   the list of scenarios, comparisons
--         analyst/budget       Mutuelle simulation, connection ranking (checked again inside)
--         admin/analyst/auditor  load report, rejected rows
--         admin/auditor        audit log, users, Ask UHIS log

CREATE OR REPLACE PACKAGE pkg_reports AS
  FUNCTION district_need                      RETURN SYS_REFCURSOR;
  FUNCTION scenarios                          RETURN SYS_REFCURSOR;
  FUNCTION scenario_allocation (p_scenario_id NUMBER) RETURN SYS_REFCURSOR;
  FUNCTION compare_scenarios   (p_scenario_1 NUMBER, p_scenario_2 NUMBER,
                                p_scenario_3 NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
  FUNCTION mutuelle            (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL,
                                p_q3 NUMBER DEFAULT NULL, p_q4 NUMBER DEFAULT NULL,
                                p_q5 NUMBER DEFAULT NULL, p_max_subsidy NUMBER DEFAULT NULL)
                                RETURN SYS_REFCURSOR;
  FUNCTION connections         (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH') RETURN SYS_REFCURSOR;
  FUNCTION support_by_quintile                RETURN SYS_REFCURSOR;
  FUNCTION support_vs_need                    RETURN SYS_REFCURSOR;
  FUNCTION forecast_accuracy                  RETURN SYS_REFCURSOR;
  FUNCTION district_forecast                  RETURN SYS_REFCURSOR;
  FUNCTION alerts                             RETURN SYS_REFCURSOR;
  FUNCTION load_report                        RETURN SYS_REFCURSOR;
  FUNCTION rejected_summary    (p_run_id NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
  FUNCTION audit_log           (p_rows NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
  FUNCTION users                              RETURN SYS_REFCURSOR;
  FUNCTION ai_questions        (p_rows NUMBER DEFAULT 20) RETURN SYS_REFCURSOR;   -- phase 8
  FUNCTION my_questions        (p_rows NUMBER DEFAULT 10) RETURN SYS_REFCURSOR;   -- chat history
END pkg_reports;
/
SHOW ERRORS PACKAGE pkg_reports

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

  c_all_roles CONSTANT VARCHAR2(60) := 'ANALYST,DISTRICT_OFFICER,BUDGET_OFFICER,ADMIN,AUDITOR';
  c_planners  CONSTANT VARCHAR2(60) := 'ANALYST,BUDGET_OFFICER,ADMIN,AUDITOR';

  -- Checks the role, then returns the district the caller is limited to:
  -- the officer's own district for a DISTRICT_OFFICER, NULL (= all districts) for the others.
  FUNCTION allowed_district (p_roles VARCHAR2) RETURN NUMBER IS
  BEGIN
    pkg_security.require_role(p_roles);
    IF pkg_security.current_role = 'DISTRICT_OFFICER' THEN
      RETURN pkg_security.current_district_id;
    END IF;
    RETURN NULL;
  END allowed_district;

  ----------------------------------------------------------------------------------------
  FUNCTION district_need RETURN SYS_REFCURSOR IS
    l_district NUMBER := allowed_district(c_all_roles);
    c          SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT need_rank, district, province, ROUND(households) AS households,
             poor_pct, health_gap_pct, wash_gap_pct, catastrophic_pct, priced_out_pct, need_index
        FROM v_district_need
       WHERE l_district IS NULL OR district_id = l_district
       ORDER BY need_rank;
    RETURN c;
  END district_need;

  FUNCTION scenarios RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_planners);
    OPEN c FOR
      SELECT s.scenario_id AS id, s.name, s.version_no AS v, s.status, s.total_budget AS budget_rwf,
             s.share_health AS sh_health, s.share_education AS sh_educ, s.share_water AS sh_water,
             s.weight_poor AS w_poor, s.weight_health AS w_health, s.weight_water AS w_wash,
             c.username AS created_by, a.username AS approved_by
        FROM policy_scenario s
        JOIN system_user c      ON c.user_id = s.created_by
        LEFT JOIN system_user a ON a.user_id = s.approved_by
       ORDER BY s.scenario_id;
    RETURN c;
  END scenarios;

  FUNCTION scenario_allocation (p_scenario_id NUMBER) RETURN SYS_REFCURSOR IS
    l_district NUMBER := allowed_district(c_all_roles);
    c          SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT district, ROUND(100 * need_share, 2) AS need_share_pct,
             health_rwf, education_rwf, water_rwf, total_rwf
        FROM v_scenario_allocation
       WHERE scenario_id = p_scenario_id
         AND (l_district IS NULL OR district_id = l_district)
       ORDER BY total_rwf DESC, district;
    RETURN c;
  END scenario_allocation;

  FUNCTION compare_scenarios (p_scenario_1 NUMBER, p_scenario_2 NUMBER,
                              p_scenario_3 NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_planners);
    OPEN c FOR
      SELECT district,
             SUM(CASE WHEN scenario_id = p_scenario_1 THEN total_rwf END) AS s1_rwf,
             SUM(CASE WHEN scenario_id = p_scenario_2 THEN total_rwf END) AS s2_rwf,
             SUM(CASE WHEN scenario_id = p_scenario_3 THEN total_rwf END) AS s3_rwf,
             SUM(CASE WHEN scenario_id = p_scenario_2 THEN total_rwf END)
           - SUM(CASE WHEN scenario_id = p_scenario_1 THEN total_rwf END) AS s2_minus_s1
        FROM v_scenario_allocation
       WHERE scenario_id IN (p_scenario_1, p_scenario_2, p_scenario_3)
       GROUP BY district
       ORDER BY s2_minus_s1 DESC NULLS LAST, district;
    RETURN c;
  END compare_scenarios;

  FUNCTION mutuelle (p_q1 NUMBER DEFAULT NULL, p_q2 NUMBER DEFAULT NULL,
                     p_q3 NUMBER DEFAULT NULL, p_q4 NUMBER DEFAULT NULL,
                     p_q5 NUMBER DEFAULT NULL, p_max_subsidy NUMBER DEFAULT NULL)
                     RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,BUDGET_OFFICER');     -- checked now, not at the first fetch
    OPEN c FOR
      SELECT district, ROUND(households) AS households, ROUND(priced_out) AS priced_out,
             ROUND(covered_by_subsidy) AS covered, ROUND(still_priced_out) AS still_priced_out,
             ROUND(subsidy_cost_rwf) AS subsidy_cost_rwf, ROUND(revenue_rwf) AS revenue_rwf
        FROM TABLE(pkg_mutuelle.simulate(p_q1, p_q2, p_q3, p_q4, p_q5, p_max_subsidy))
       ORDER BY district;
    RETURN c;
  END mutuelle;

  FUNCTION connections (p_budget NUMBER, p_service VARCHAR2 DEFAULT 'BOTH') RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,BUDGET_OFFICER');
    OPEN c FOR
      SELECT priority, district, service, ROUND(unserved_households) AS unserved,
             ROUND(poor_unserved) AS poor_unserved, funded_households AS funded,
             funded_cost_rwf, ROUND(poor_reached) AS poor_reached, budget_left_rwf, status
        FROM TABLE(pkg_infrastructure.rank_connections(p_budget, p_service))
       ORDER BY priority;
    RETURN c;
  END connections;

  FUNCTION support_by_quintile RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_all_roles);                       -- national figures
    OPEN c FOR
      SELECT quintile, ROUND(households) AS households, ROUND(supported) AS supported,
             coverage_pct, share_of_support_pct
        FROM v_support_by_quintile
       ORDER BY quintile;
    RETURN c;
  END support_by_quintile;

  FUNCTION support_vs_need RETURN SYS_REFCURSOR IS
    l_district NUMBER := allowed_district(c_all_roles);
    c          SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT underserved_rank AS rank, district, ROUND(poor_households) AS poor_households,
             ROUND(supported_households) AS supported, poor_covered_pct, exclusion_error_pct,
             inclusion_error_pct, support_to_need
        FROM v_support_vs_need
       WHERE l_district IS NULL OR district_id = l_district
       ORDER BY underserved_rank;
    RETURN c;
  END support_vs_need;

  FUNCTION forecast_accuracy RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_all_roles);
    OPEN c FOR
      SELECT method, districts, mae_points, rmse_points, max_error_points, is_selected
        FROM v_forecast_accuracy
       ORDER BY mae_points;
    RETURN c;
  END forecast_accuracy;

  FUNCTION district_forecast RETURN SYS_REFCURSOR IS
    l_district NUMBER := allowed_district(c_all_roles);
    c          SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT f.district, f.rate_now AS rate_2024, f.forecast_rate AS forecast_2027,
             f.other_method_rate AS other_method, f.fall_per_year, f.alert
        FROM v_district_forecast f
       WHERE l_district IS NULL
          OR f.district = (SELECT name FROM location WHERE location_id = l_district)
       ORDER BY f.forecast_rate DESC;
    RETURN c;
  END district_forecast;

  FUNCTION alerts RETURN SYS_REFCURSOR IS
    l_district NUMBER := allowed_district(c_all_roles);
    c          SYS_REFCURSOR;
  BEGIN
    OPEN c FOR
      SELECT TO_CHAR(a.created_at, 'DD-MON HH24:MI') AS created, a.alert_type AS type, a.severity,
             l.name AS district, a.scenario_id AS scenario, a.message
        FROM alert a
        LEFT JOIN location l ON l.location_id = a.location_id
       WHERE l_district IS NULL OR a.location_id = l_district
       ORDER BY a.alert_id DESC;
    RETURN c;
  END alerts;

  FUNCTION load_report RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,ANALYST,AUDITOR');
    OPEN c FOR
      SELECT run_id, source_file, started_by, TO_CHAR(started_at, 'DD-MON HH24:MI') AS started,
             rows_read, rows_loaded, rows_corrected, rows_rejected, status
        FROM import_run
       ORDER BY run_id;
    RETURN c;
  END load_report;

  FUNCTION rejected_summary (p_run_id NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,ANALYST,AUDITOR');
    OPEN c FOR
      SELECT run_id, action, reason_code, COUNT(*) AS rows_affected, MIN(reason_text) AS example
        FROM rejected_record
       WHERE p_run_id IS NULL OR run_id = p_run_id
       GROUP BY run_id, action, reason_code
       ORDER BY run_id, rows_affected DESC;
    RETURN c;
  END rejected_summary;

  FUNCTION audit_log (p_rows NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,AUDITOR');
    OPEN c FOR
      SELECT audit_id AS id, TO_CHAR(action_at, 'DD-MON HH24:MI:SS') AS at, username, action,
             table_name, record_key, SUBSTR(old_value, 1, 40) AS old_value, SUBSTR(new_value, 1, 60) AS new_value
        FROM audit_log
       ORDER BY audit_id DESC
       FETCH FIRST LEAST(GREATEST(NVL(p_rows, 30), 1), 500) ROWS ONLY;
    RETURN c;
  END audit_log;

  FUNCTION users RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,AUDITOR');
    OPEN c FOR
      SELECT u.username, u.full_name, u.role, u.status, l.name AS district,
             TO_CHAR(u.created_at, 'DD-MON-YYYY') AS created
        FROM system_user u
        LEFT JOIN location l ON l.location_id = u.district_id
       ORDER BY u.role, u.username;                      -- never the password hash
    RETURN c;
  END users;

  FUNCTION ai_questions (p_rows NUMBER DEFAULT 20) RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,AUDITOR');
    OPEN c FOR
      SELECT q.query_id AS id, TO_CHAR(q.asked_at, 'DD-MON HH24:MI') AS asked, q.username,
             q.intent AS area, q.refused, p.prompt_name || ' v' || p.version_no AS prompt,
             SUBSTR(q.question, 1, 60) AS question,
             SUBSTR(REPLACE(DBMS_LOB.SUBSTR(q.answer, 200, 1), CHR(10), ' '), 1, 90) AS answer
        FROM ai_query_log q
        LEFT JOIN ai_prompt p ON p.prompt_id = q.prompt_id
       ORDER BY q.query_id DESC
       FETCH FIRST LEAST(GREATEST(NVL(p_rows, 20), 1), 200) ROWS ONLY;
    RETURN c;
  END ai_questions;

  -- The caller's OWN recent questions with the full answers (any role): the chat history of
  -- the desktop app. WHERE username = the logged-in user, so nobody sees another user's
  -- questions; ai_questions above stays the audit view of everyone's (ADMIN, AUDITOR).
  FUNCTION my_questions (p_rows NUMBER DEFAULT 10) RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_all_roles);
    OPEN c FOR
      SELECT q.query_id AS id, TO_CHAR(q.asked_at, 'DD-MON HH24:MI') AS asked, q.refused,
             q.question, DBMS_LOB.SUBSTR(q.answer, 4000, 1) AS answer,
             q.intent AS area, p.prompt_name || ' v' || p.version_no AS prompt
        FROM ai_query_log q
        LEFT JOIN ai_prompt p ON p.prompt_id = q.prompt_id
       WHERE q.username = pkg_security.current_username
       ORDER BY q.query_id DESC
       FETCH FIRST LEAST(GREATEST(NVL(p_rows, 10), 1), 50) ROWS ONLY;
    RETURN c;
  END my_questions;

END pkg_reports;
/
SHOW ERRORS PACKAGE BODY pkg_reports
