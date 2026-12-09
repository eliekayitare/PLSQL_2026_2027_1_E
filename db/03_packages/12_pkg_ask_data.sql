-- PKG_ASK_DATA (phase 8, decision D22): the DATA side of Ask UHIS, in URUGO.
-- The AI side (URUGO_API.PKG_ASK) calls Ollama but cannot read any table (D20). It gets:
--   get_prompt    the active version of a prompt the student wrote (AI_PROMPT)
--   facts         the LIVE data of one data area, as JSON, read at the moment of the question
--   log_question  one row in AI_QUERY_LOG per question (answered or refused)
--
-- The model chooses a data area from a fixed list (the whitelist below); it never writes SQL,
-- so no question can reach data outside these areas. Each area gives the WHOLE table (e.g. all
-- 30 districts with every metric) plus the meaning of each column, so the model can answer any
-- question about it: rankings, one district, comparisons. Aggregates only: no household, no person.
-- Every call checks the login, the ACTIVE status and the role; a DISTRICT_OFFICER gets only
-- their own district's rows.
-- Narrowing (D24): a 3B model misreads a 30-row table (measured: it mixed up rows and could not
-- find a maximum), so the database does the reading. The model only names WHAT to look at, and
-- facts() then keeps the districts named in the question, or sorts by the column the question
-- ranks by and keeps the top 5 with that column only. Names and columns are matched against the
-- data itself, so the model's words can never become SQL.

CREATE OR REPLACE PACKAGE pkg_ask_data AS
  c_areas CONSTANT VARCHAR2(200) :=
    'DISTRICT_NEED,SUPPORT,FORECAST,INFRASTRUCTURE,SCENARIOS,ALERTS,DATA_QUALITY';

  -- The active prompt with the highest version: 'CLASSIFY' or 'ANSWER'. Any logged-in role.
  PROCEDURE get_prompt (p_name VARCHAR2, p_text OUT CLOB, p_prompt_id OUT NUMBER);

  -- Live facts of one area as a JSON document. Raises -20302 for an area not in c_areas,
  -- -20012 when the role may not see that area (SCENARIOS, DATA_QUALITY).
  -- Optional narrowing of the 'districts' rows:
  --   p_districts  names separated by commas: keep only those districts
  --   p_sort_by    a numeric column of the rows: keep the 5 districts with the highest (or, when
  --                p_order = 'lowest', the lowest) value, with that column only
  --   unknown names or columns are ignored (all rows are given). "scope" says what is included.
  FUNCTION facts (p_area      VARCHAR2,
                   p_districts VARCHAR2 DEFAULT NULL,
                   p_sort_by   VARCHAR2 DEFAULT NULL,
                   p_order     VARCHAR2 DEFAULT NULL) RETURN CLOB;

  PROCEDURE log_question (p_question  VARCHAR2,
                          p_area      VARCHAR2,
                          p_facts     CLOB,
                          p_answer    CLOB,
                          p_prompt_id NUMBER,
                          p_refused   VARCHAR2);
END pkg_ask_data;
/
SHOW ERRORS PACKAGE pkg_ask_data

CREATE OR REPLACE PACKAGE BODY pkg_ask_data AS

  c_all_roles CONSTANT VARCHAR2(60) := 'ANALYST,DISTRICT_OFFICER,BUDGET_OFFICER,ADMIN,AUDITOR';

  FUNCTION allowed_district (p_roles VARCHAR2) RETURN NUMBER IS
  BEGIN
    pkg_security.require_role(p_roles);
    IF pkg_security.current_role = 'DISTRICT_OFFICER' THEN
      RETURN pkg_security.current_district_id;
    END IF;
    RETURN NULL;
  END allowed_district;

  PROCEDURE get_prompt (p_name VARCHAR2, p_text OUT CLOB, p_prompt_id OUT NUMBER) IS
  BEGIN
    pkg_security.require_role(c_all_roles);
    SELECT prompt_id, prompt_text INTO p_prompt_id, p_text
      FROM ai_prompt
     WHERE prompt_name = UPPER(p_name) AND is_active = 'Y'
     ORDER BY version_no DESC
     FETCH FIRST 1 ROW ONLY;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_errors.raise_error(pkg_errors.c_ai_bad_question,
        'no active prompt ' || UPPER(p_name) || ': run 07_seed/07_ai_prompt.sql');
  END get_prompt;

  ----------------------------------------------------------------------------------------
  -- D24: narrow the 'districts' rows of the facts (see the spec), and put "scope" first.
  FUNCTION narrow (p_json      CLOB,
                   p_scope     VARCHAR2,
                   p_districts VARCHAR2,
                   p_sort_by   VARCHAR2,
                   p_order     VARCHAR2) RETURN CLOB IS
    TYPE t_used IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
    l_obj      JSON_OBJECT_T := JSON_OBJECT_T.PARSE(p_json);
    l_result   JSON_OBJECT_T := JSON_OBJECT_T();
    l_rows     JSON_ARRAY_T;
    l_kept     JSON_ARRAY_T := JSON_ARRAY_T();
    l_row      JSON_OBJECT_T;
    l_short    JSON_OBJECT_T;
    l_meaning  JSON_OBJECT_T;
    l_keys     JSON_KEY_LIST;
    l_used     t_used;
    l_scope    VARCHAR2(300) := p_scope;
    l_names    VARCHAR2(1000) := ',' || UPPER(REGEXP_REPLACE(p_districts, '\s*,\s*', ',')) || ',';
    l_key      VARCHAR2(40)  := LOWER(TRIM(p_sort_by));
    l_highest  BOOLEAN       := NVL(LOWER(TRIM(p_order)), 'highest') <> 'lowest';
    l_best     PLS_INTEGER;
    l_best_val NUMBER;
    l_val      NUMBER;
  BEGIN
    IF l_obj.has('districts') THEN
      l_rows := l_obj.get_array('districts');
      IF l_rows.get_size > 1 AND TRIM(p_districts) IS NOT NULL THEN
        -- 1. the districts named in the question
        FOR i IN 0 .. l_rows.get_size - 1 LOOP
          l_row := TREAT(l_rows.get(i) AS JSON_OBJECT_T);
          IF INSTR(l_names, ',' || UPPER(l_row.get_string('district')) || ',') > 0 THEN
            l_kept.append(l_row);
          END IF;
        END LOOP;
        IF l_kept.get_size > 0 THEN
          l_obj.put('districts', l_kept);
          l_scope := 'only the districts named in the question';
        END IF;
      ELSIF l_rows.get_size > 1 AND l_key IS NOT NULL
            AND TREAT(l_rows.get(0) AS JSON_OBJECT_T).has(l_key)
            AND TREAT(l_rows.get(0) AS JSON_OBJECT_T).get(l_key).is_number THEN
        -- 2. the top 5 by one column: pick the best unused row 5 times (30 rows: simple is enough)
        FOR n IN 1 .. LEAST(5, l_rows.get_size) LOOP
          l_best := NULL;
          FOR i IN 0 .. l_rows.get_size - 1 LOOP
            IF NOT l_used.EXISTS(i) THEN
              l_val := TREAT(l_rows.get(i) AS JSON_OBJECT_T).get_number(l_key);
              IF l_val IS NOT NULL AND (l_best IS NULL
                                        OR (l_highest AND l_val > l_best_val)
                                        OR (NOT l_highest AND l_val < l_best_val)) THEN
                l_best := i;
                l_best_val := l_val;
              END IF;
            END IF;
          END LOOP;
          EXIT WHEN l_best IS NULL;
          l_used(l_best) := TRUE;
          l_row   := TREAT(l_rows.get(l_best) AS JSON_OBJECT_T);
          l_short := JSON_OBJECT_T();
          l_short.put('district', l_row.get_string('district'));
          l_short.put(l_key, l_row.get_number(l_key));
          l_kept.append(l_short);
        END LOOP;
        l_scope := 'the ' || l_kept.get_size || ' districts (of ' || l_rows.get_size || ') with the '
                   || CASE WHEN l_highest THEN 'highest' ELSE 'lowest' END || ' ' || l_key
                   || ', in that order: the first one is the ' || CASE WHEN l_highest THEN 'highest' ELSE 'lowest' END;
        l_obj.put('districts', l_kept);
        IF l_obj.has('meaning') THEN                   -- keep the meaning of that column only
          l_meaning := JSON_OBJECT_T();
          IF l_obj.get_object('meaning').has(l_key) THEN
            l_meaning.put(l_key, l_obj.get_object('meaning').get_string(l_key));
          END IF;
          l_obj.put('meaning', l_meaning);
        END IF;
      END IF;
    END IF;

    -- "scope" first: a small model reads the start of the facts most carefully
    IF l_scope IS NOT NULL THEN
      l_result.put('scope', l_scope);
    END IF;
    l_keys := l_obj.get_keys;
    FOR i IN 1 .. l_keys.COUNT LOOP
      l_result.put(l_keys(i), l_obj.get(l_keys(i)));
    END LOOP;
    RETURN l_result.to_clob;
  END narrow;

  ----------------------------------------------------------------------------------------
  FUNCTION facts (p_area      VARCHAR2,
                   p_districts VARCHAR2 DEFAULT NULL,
                   p_sort_by   VARCHAR2 DEFAULT NULL,
                   p_order     VARCHAR2 DEFAULT NULL) RETURN CLOB IS
    l_area     VARCHAR2(30) := UPPER(TRIM(p_area));
    l_district NUMBER;
    l_json     CLOB;
    l_scope    VARCHAR2(300);
  BEGIN
    IF l_area IS NULL OR INSTR(',' || c_areas || ',', ',' || l_area || ',') = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_ai_bad_question, 'unknown data area ' || NVL(l_area, '(none)'));
    END IF;

    IF l_area = 'DISTRICT_NEED' THEN
      l_district := allowed_district(c_all_roles);
      SELECT JSON_OBJECT(
               'area'    VALUE l_area,
               'source'  VALUE 'EICV7 household survey 2023/24 (NISR), weighted to all households of Rwanda; computed by UHIS',
               'meaning' VALUE JSON_OBJECT(
                  'need_rank'          VALUE '1 = the district with the greatest need of the 30',
                  'poor_pct'           VALUE '% of people below the national poverty line',
                  'health_gap_pct'     VALUE '% of people more than 60 minutes from the nearest health facility',
                  'water_gap_pct'      VALUE '% of people without basic drinking water (improved source within 30 minutes)',
                  'sanitation_gap_pct' VALUE '% of people without improved sanitation',
                  'catastrophic_pct'   VALUE '% of people in households spending more than 10% of consumption on health',
                  'priced_out_pct'     VALUE '% of people in households that cannot afford the Mutuelle health insurance contribution',
                  'need_index'         VALUE 'combined need score from 0 to 1 (poverty, health gap, water/sanitation gap, equal weights)'),
               'districts' VALUE JSON_ARRAYAGG(
                  JSON_OBJECT('district' VALUE district, 'province' VALUE province, 'need_rank' VALUE need_rank,
                              'people' VALUE ROUND(people), 'poor_pct' VALUE poor_pct,
                              'health_gap_pct' VALUE health_gap_pct, 'water_gap_pct' VALUE water_gap_pct,
                              'sanitation_gap_pct' VALUE sanitation_gap_pct, 'catastrophic_pct' VALUE catastrophic_pct,
                              'priced_out_pct' VALUE priced_out_pct, 'need_index' VALUE need_index)
                  ORDER BY need_rank RETURNING CLOB)
               RETURNING CLOB)
        INTO l_json
        FROM v_district_need
       WHERE l_district IS NULL OR district_id = l_district;

    ELSIF l_area = 'SUPPORT' THEN
      l_district := allowed_district(c_all_roles);
      SELECT JSON_OBJECT(
               'area'    VALUE l_area,
               'source'  VALUE 'EICV7 2023/24: households receiving VUP Direct Support, VUP Public Works or NSDS; computed by UHIS',
               'meaning' VALUE JSON_OBJECT(
                  'quintile'             VALUE 'consumption quintile, 1 = poorest fifth of households',
                  'coverage_pct'         VALUE '% of households of the quintile that receive support',
                  'share_of_support_pct' VALUE '% of all supported households that are in this quintile',
                  'poor_covered_pct'     VALUE '% of the district''s poor households that receive support',
                  'exclusion_error_pct'  VALUE '% of the district''s poor households that receive NO support',
                  'inclusion_error_pct'  VALUE '% of supported households in the district that are not poor',
                  'support_to_need'      VALUE 'share of support divided by share of poor households; below 1 = under-served',
                  'underserved_rank'     VALUE '1 = the most under-served district'),
               'quintiles' VALUE (SELECT JSON_ARRAYAGG(
                                           JSON_OBJECT('quintile' VALUE quintile, 'households' VALUE ROUND(households),
                                                       'supported' VALUE ROUND(supported), 'coverage_pct' VALUE coverage_pct,
                                                       'share_of_support_pct' VALUE share_of_support_pct)
                                           ORDER BY quintile RETURNING CLOB)
                                    FROM v_support_by_quintile) FORMAT JSON,
               'districts' VALUE (SELECT JSON_ARRAYAGG(
                                           JSON_OBJECT('district' VALUE district, 'underserved_rank' VALUE underserved_rank,
                                                       'poor_households' VALUE ROUND(poor_households),
                                                       'supported_households' VALUE ROUND(supported_households),
                                                       'poor_covered_pct' VALUE poor_covered_pct,
                                                       'exclusion_error_pct' VALUE exclusion_error_pct,
                                                       'inclusion_error_pct' VALUE inclusion_error_pct,
                                                       'support_to_need' VALUE support_to_need)
                                           ORDER BY underserved_rank RETURNING CLOB)
                                    FROM v_support_vs_need
                                   WHERE l_district IS NULL OR district_id = l_district) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;

    ELSIF l_area = 'FORECAST' THEN
      l_district := allowed_district(c_all_roles);
      SELECT JSON_OBJECT(
               'area'    VALUE l_area,
               'source'  VALUE 'NISR district poverty rates (EICV3 to EICV7); 2027 forecast computed by UHIS',
               'meaning' VALUE JSON_OBJECT(
                  'rate_2024'     VALUE '% of people below the poverty line in 2024 (EICV7, new poverty line)',
                  'forecast_2027' VALUE 'forecast % for 2027 with the selected method',
                  'fall_per_year' VALUE 'points of poverty lost per year from 2024 to 2027; below 0.5 = improving too slowly',
                  'alert'         VALUE 'WARNING = improving too slowly, CRITICAL = expected to get worse, empty = none',
                  'mae_points'    VALUE 'mean error of a method when it predicted 2017 from 2011 and 2014 (lower is better)',
                  'caveat'        VALUE 'both methods were less accurate than assuming no change: read the forecast as a direction, not a precise number'),
               'methods' VALUE (SELECT JSON_ARRAYAGG(
                                         JSON_OBJECT('method' VALUE method, 'mae_points' VALUE mae_points,
                                                     'selected' VALUE is_selected)
                                         ORDER BY mae_points RETURNING CLOB)
                                  FROM v_forecast_accuracy) FORMAT JSON,
               'districts' VALUE (SELECT JSON_ARRAYAGG(
                                           JSON_OBJECT('district' VALUE f.district, 'rate_2024' VALUE f.rate_now,
                                                       'forecast_2027' VALUE f.forecast_rate,
                                                       'fall_per_year' VALUE f.fall_per_year, 'alert' VALUE f.alert)
                                           ORDER BY f.forecast_rate DESC RETURNING CLOB)
                                    FROM v_district_forecast f
                                   WHERE l_district IS NULL
                                      OR f.district = (SELECT name FROM location WHERE location_id = l_district)) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;

    ELSIF l_area = 'INFRASTRUCTURE' THEN
      l_district := allowed_district(c_all_roles);
      SELECT JSON_OBJECT(
               'area'    VALUE l_area,
               'source'  VALUE 'EICV7 2023/24, weighted households; connection costs are UHIS assumptions (unverified)',
               'meaning' VALUE JSON_OBJECT(
                  'no_water_households' VALUE 'households with no water connection in the dwelling or compound',
                  'no_grid_households'  VALUE 'households not connected to the electricity grid',
                  'no_water_poor'       VALUE 'of them, poor households',
                  'water_connection_rwf'       VALUE 'assumed cost of one water connection',
                  'electricity_connection_rwf' VALUE 'assumed cost of one electricity connection'),
               'water_connection_rwf' VALUE (SELECT MAX(c.amount_rwf) KEEP (DENSE_RANK LAST ORDER BY c.valid_from)
                                               FROM service_cost c JOIN service_category s
                                                 ON s.service_category_id = c.service_category_id
                                              WHERE s.service_group = 'WATER' AND c.cost_type = 'PER_CONNECTION'),
               'electricity_connection_rwf' VALUE (SELECT MAX(c.amount_rwf) KEEP (DENSE_RANK LAST ORDER BY c.valid_from)
                                                     FROM service_cost c JOIN service_category s
                                                       ON s.service_category_id = c.service_category_id
                                                    WHERE s.service_group = 'ENERGY' AND c.cost_type = 'PER_CONNECTION'),
               'districts' VALUE (SELECT JSON_ARRAYAGG(
                                           JSON_OBJECT('district' VALUE district, 'households' VALUE ROUND(households),
                                                       'no_water_households' VALUE ROUND(no_water_households),
                                                       'no_water_poor' VALUE ROUND(no_water_poor), 'no_water_pct' VALUE no_water_pct,
                                                       'no_grid_households' VALUE ROUND(no_grid_households),
                                                       'no_grid_poor' VALUE ROUND(no_grid_poor), 'no_grid_pct' VALUE no_grid_pct)
                                           ORDER BY district RETURNING CLOB)
                                    FROM v_infrastructure_gap
                                   WHERE l_district IS NULL OR district_id = l_district) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;

    ELSIF l_area = 'SCENARIOS' THEN
      pkg_security.require_role('ANALYST,BUDGET_OFFICER,ADMIN,AUDITOR');
      SELECT JSON_OBJECT(
               'area'    VALUE l_area,
               'source'  VALUE 'UHIS budget scenarios and the DISTRICT_SERVICES programme (budget is an assumption)',
               'meaning' VALUE JSON_OBJECT(
                  'status'           VALUE 'DRAFT, SUBMITTED, APPROVED (locked) or REJECTED',
                  'share_*'          VALUE 'part of the scenario budget for health, education and water (fractions of 1)',
                  'programme'        VALUE 'total budget of the programme, and what approved scenarios have not yet used'),
               'programme' VALUE (SELECT JSON_OBJECT('code' VALUE code, 'total_budget_rwf' VALUE total_budget,
                                                     'remaining_rwf' VALUE remaining_funds)
                                    FROM government_program WHERE code = 'DISTRICT_SERVICES') FORMAT JSON,
               'scenarios' VALUE (SELECT JSON_ARRAYAGG(
                                           JSON_OBJECT('id' VALUE s.scenario_id, 'name' VALUE s.name,
                                                       'version' VALUE s.version_no, 'status' VALUE s.status,
                                                       'budget_rwf' VALUE s.total_budget,
                                                       'share_health' VALUE s.share_health,
                                                       'share_education' VALUE s.share_education,
                                                       'share_water' VALUE s.share_water,
                                                       'created_by' VALUE c.username, 'approved_by' VALUE a.username)
                                           ORDER BY s.scenario_id RETURNING CLOB)
                                    FROM policy_scenario s
                                    JOIN system_user c      ON c.user_id = s.created_by
                                    LEFT JOIN system_user a ON a.user_id = s.approved_by) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;

    ELSIF l_area = 'ALERTS' THEN
      l_district := allowed_district(c_all_roles);
      SELECT JSON_OBJECT(
               'area'   VALUE l_area,
               'source' VALUE 'alerts written automatically by UHIS triggers (budget and forecast), newest first',
               'alerts' VALUE (SELECT JSON_ARRAYAGG(
                                        JSON_OBJECT('created' VALUE TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI'),
                                                    'type' VALUE a.alert_type, 'severity' VALUE a.severity,
                                                    'district' VALUE l.name, 'message' VALUE a.message)
                                        ORDER BY a.alert_id DESC RETURNING CLOB)
                                 FROM (SELECT * FROM alert
                                        WHERE l_district IS NULL OR location_id = l_district
                                        ORDER BY alert_id DESC FETCH FIRST 30 ROWS ONLY) a
                                 LEFT JOIN location l ON l.location_id = a.location_id) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;

    ELSE                                                      -- DATA_QUALITY
      pkg_security.require_role('ADMIN,ANALYST,AUDITOR');
      SELECT JSON_OBJECT(
               'area'   VALUE l_area,
               'source' VALUE 'UHIS import of the EICV7 survey files: one run per file',
               'runs'   VALUE (SELECT JSON_ARRAYAGG(
                                        JSON_OBJECT('file' VALUE source_file, 'rows_read' VALUE rows_read,
                                                    'rows_loaded' VALUE rows_loaded, 'rows_corrected' VALUE rows_corrected,
                                                    'rows_rejected' VALUE rows_rejected, 'status' VALUE status)
                                        ORDER BY run_id RETURNING CLOB)
                                 FROM import_run) FORMAT JSON,
               'reasons' VALUE (SELECT JSON_ARRAYAGG(
                                         JSON_OBJECT('action' VALUE action, 'reason' VALUE reason_code,
                                                     'rows' VALUE n, 'example' VALUE example)
                                         ORDER BY n DESC RETURNING CLOB)
                                  FROM (SELECT action, reason_code, COUNT(*) AS n, MIN(reason_text) AS example
                                          FROM rejected_record GROUP BY action, reason_code)) FORMAT JSON
               RETURNING CLOB)
        INTO l_json
        FROM dual;
    END IF;

    IF l_district IS NOT NULL THEN
      SELECT 'only the district of the user: ' || name || ' ("my district" means ' || name || ')'
        INTO l_scope FROM location WHERE location_id = l_district;
    ELSIF l_area IN ('DISTRICT_NEED', 'SUPPORT', 'FORECAST', 'INFRASTRUCTURE') THEN
      l_scope := 'all 30 districts of Rwanda';
    END IF;
    RETURN narrow(l_json, l_scope, SUBSTR(p_districts, 1, 1000), SUBSTR(p_sort_by, 1, 40), SUBSTR(p_order, 1, 10));
  END facts;

  ----------------------------------------------------------------------------------------
  PROCEDURE log_question (p_question  VARCHAR2,
                          p_area      VARCHAR2,
                          p_facts     CLOB,
                          p_answer    CLOB,
                          p_prompt_id NUMBER,
                          p_refused   VARCHAR2) IS
  BEGIN
    pkg_security.require_role(c_all_roles);
    INSERT INTO ai_query_log (username, question, intent, view_used, facts_used, answer, prompt_id, refused)
    VALUES (pkg_security.current_username, SUBSTR(p_question, 1, 1000), p_area,
            CASE WHEN p_facts IS NOT NULL THEN 'PKG_ASK_DATA.' || p_area END,
            p_facts, p_answer, p_prompt_id, CASE WHEN p_refused = 'Y' THEN 'Y' ELSE 'N' END);
    COMMIT;
  END log_question;

END pkg_ask_data;
/
SHOW ERRORS PACKAGE BODY pkg_ask_data
