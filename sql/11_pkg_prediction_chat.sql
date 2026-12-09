-- =====================================================================
-- 11_pkg_prediction_chat.sql  (run as RSAMS)
-- PKG_PREDICTION : stores model results from the Python notebook in
--                  Oracle (the notebook only computes numbers; the rules
--                  - who may save, valid values, threshold alerts - live
--                  here and in trg_predictions_alert).
-- PKG_CHAT       : server-side guard for the "Ask your system" chatbot:
--                  validates AI-generated SQL (read-only, V_AI_* views
--                  only) and keeps a log of every question.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_prediction AS
  -- removes previous forecasts of one model so the notebook can be re-run
  PROCEDURE clear_model (p_model_name IN VARCHAR2);

  PROCEDURE save_prediction (p_police_force IN NUMBER,
                             p_period_start IN DATE,
                             p_model_name   IN VARCHAR2,
                             p_value        IN NUMBER,
                             p_threshold    IN NUMBER DEFAULT NULL,   -- NULL = PL/SQL works it out
                             p_metric       IN VARCHAR2 DEFAULT 'WEEKLY_COLLISIONS');

  PROCEDURE save_evaluation (p_model_name IN VARCHAR2, p_test_period IN VARCHAR2,
                             p_mae IN NUMBER, p_rmse IN NUMBER, p_mape IN NUMBER,
                             p_selected IN VARCHAR2 DEFAULT 'N',
                             p_metric IN VARCHAR2 DEFAULT 'WEEKLY_COLLISIONS');

  -- Warning level for a force = its 75th-percentile 7-day collision count in the
  -- loaded data (7-day periods counted back from the last loaded date)
  FUNCTION weekly_threshold (p_police_force IN NUMBER) RETURN NUMBER;

  -- 'ABOVE THRESHOLD' / 'NORMAL' / 'NO FORECAST' for the next forecast week
  FUNCTION forecast_status (p_police_force IN NUMBER) RETURN VARCHAR2;
  FUNCTION get_forecasts (p_only_alerts IN VARCHAR2 DEFAULT 'N') RETURN SYS_REFCURSOR;
  FUNCTION get_model_comparison RETURN SYS_REFCURSOR;
  PROCEDURE print_forecast_warnings;
END pkg_prediction;
/

CREATE OR REPLACE PACKAGE BODY pkg_prediction AS
  c_roles CONSTANT VARCHAR2(40) := 'ANALYST';

  PROCEDURE clear_model (p_model_name IN VARCHAR2) IS
    l_n NUMBER;
  BEGIN
    pkg_security.require_role(c_roles);
    DELETE FROM predictions WHERE model_name = p_model_name;
    l_n := SQL%ROWCOUNT;
    DELETE FROM model_evaluations WHERE model_name = p_model_name;
    -- alerts of the old forecasts are closed, not deleted (they stay as history)
    UPDATE risk_alerts
       SET status = 'ACKNOWLEDGED', acknowledged_by = 'SYSTEM: model re-run', acknowledged_at = SYSTIMESTAMP
     WHERE alert_type = 'PREDICTION_THRESHOLD' AND status = 'OPEN'
       AND reference_key LIKE '%/' || p_model_name;
    pkg_security.audit_event('CLEAR_PREDICTIONS', 'PREDICTIONS', p_model_name, NULL, NULL,
                             l_n || ' forecasts removed before re-training, ' || SQL%ROWCOUNT || ' open alerts closed');
    COMMIT;
  END clear_model;

  FUNCTION weekly_threshold (p_police_force IN NUMBER) RETURN NUMBER IS
    l_last  DATE;
    l_first DATE;
    l_thr   NUMBER;
  BEGIN
    SELECT MAX(collision_date) INTO l_last FROM collisions;
    l_first := l_last - 52 * 7 + 1;            -- 52 full 7-day periods ending on the last loaded day
    WITH weeks AS (SELECT LEVEL - 1 AS wk FROM dual CONNECT BY LEVEL <= 52),
         counts AS (SELECT FLOOR((collision_date - l_first) / 7) AS wk, COUNT(*) AS n
                      FROM collisions
                     WHERE police_force_code = p_police_force AND collision_date >= l_first
                     GROUP BY FLOOR((collision_date - l_first) / 7))
    SELECT PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY NVL(c.n, 0))
      INTO l_thr
      FROM weeks w LEFT JOIN counts c ON c.wk = w.wk;
    RETURN ROUND(l_thr, 2);
  END weekly_threshold;

  PROCEDURE save_prediction (p_police_force IN NUMBER, p_period_start IN DATE, p_model_name IN VARCHAR2,
                             p_value IN NUMBER, p_threshold IN NUMBER DEFAULT NULL,
                             p_metric IN VARCHAR2 DEFAULT 'WEEKLY_COLLISIONS') IS
    l_n   PLS_INTEGER;
    l_thr NUMBER;
  BEGIN
    pkg_security.require_role(c_roles);
    IF p_value IS NULL OR p_value < 0 THEN
      pkg_err.raise_error(pkg_err.c_prediction_invalid, 'Predicted value must be zero or more.');
    END IF;
    IF p_threshold IS NOT NULL AND p_threshold <= 0 THEN   -- optional override must be positive
      pkg_err.raise_error(pkg_err.c_prediction_invalid, 'Threshold must be positive.');
    END IF;
    IF p_model_name IS NULL THEN
      pkg_err.raise_error(pkg_err.c_prediction_invalid, 'Model name is required.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM police_forces WHERE police_force_code = p_police_force;
    IF l_n = 0 THEN
      pkg_err.raise_error(pkg_err.c_prediction_invalid, 'Police force ' || p_police_force || ' does not exist.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM collisions WHERE collision_date >= TRUNC(p_period_start);
    IF l_n > 0 THEN
      pkg_err.raise_error(pkg_err.c_prediction_invalid,
        'Week ' || TO_CHAR(p_period_start, 'DD-MON-YYYY') || ' is not in the future of the loaded data.');
    END IF;

    l_thr := NVL(p_threshold, weekly_threshold(p_police_force));   -- warning level is a PL/SQL rule

    MERGE INTO predictions p
    USING (SELECT p_police_force f, p_metric m, TRUNC(p_period_start) d, p_model_name mn FROM dual) s
       ON (p.police_force_code = s.f AND p.target_metric = s.m AND p.period_start = s.d AND p.model_name = s.mn)
     WHEN MATCHED THEN UPDATE SET p.predicted_value = p_value, p.threshold_value = l_thr
     WHEN NOT MATCHED THEN INSERT (police_force_code, target_metric, period_start, period_end, model_name,
                                   predicted_value, threshold_value)
          VALUES (p_police_force, p_metric, TRUNC(p_period_start), TRUNC(p_period_start) + 6, p_model_name,
                  p_value, l_thr);
  END save_prediction;

  PROCEDURE save_evaluation (p_model_name IN VARCHAR2, p_test_period IN VARCHAR2,
                             p_mae IN NUMBER, p_rmse IN NUMBER, p_mape IN NUMBER,
                             p_selected IN VARCHAR2 DEFAULT 'N',
                             p_metric IN VARCHAR2 DEFAULT 'WEEKLY_COLLISIONS') IS
  BEGIN
    pkg_security.require_role(c_roles);
    IF p_mae < 0 OR p_rmse < 0 THEN
      pkg_err.raise_error(pkg_err.c_prediction_invalid, 'Error metrics cannot be negative.');
    END IF;
    IF UPPER(p_selected) = 'Y' THEN
      UPDATE model_evaluations SET is_selected = 'N' WHERE target_metric = p_metric;
    END IF;
    INSERT INTO model_evaluations (model_name, target_metric, test_period, mae, rmse, mape_pct, is_selected, created_by)
    VALUES (p_model_name, p_metric, p_test_period, p_mae, p_rmse, p_mape, UPPER(p_selected), pkg_security.current_username);
    pkg_security.audit_event('SAVE_EVALUATION', 'MODEL_EVALUATIONS', p_model_name, NULL,
                             'MAE=' || p_mae || '; RMSE=' || p_rmse || '; selected=' || UPPER(p_selected));
    COMMIT;
  END save_evaluation;

  FUNCTION forecast_status (p_police_force IN NUMBER) RETURN VARCHAR2 IS
    l_flag predictions.exceeds_threshold%TYPE;
  BEGIN
    SELECT exceeds_threshold INTO l_flag
      FROM (SELECT p.exceeds_threshold
              FROM predictions p
              JOIN model_evaluations e ON e.model_name = p.model_name AND e.is_selected = 'Y'
             WHERE p.police_force_code = p_police_force
             ORDER BY p.period_start)
     WHERE ROWNUM = 1;
    RETURN CASE l_flag WHEN 'Y' THEN 'ABOVE THRESHOLD' ELSE 'NORMAL' END;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RETURN 'NO FORECAST';
  END forecast_status;

  FUNCTION get_forecasts (p_only_alerts IN VARCHAR2 DEFAULT 'N') RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    OPEN l_rc FOR
      SELECT f.force_name AS police_force, p.period_start AS week_start, p.model_name,
             ROUND(p.predicted_value, 1) AS predicted, ROUND(p.threshold_value, 1) AS threshold,
             p.exceeds_threshold, NVL(e.is_selected, 'N') AS selected_model
        FROM predictions p
        JOIN police_forces f ON f.police_force_code = p.police_force_code
        LEFT JOIN model_evaluations e ON e.model_name = p.model_name AND e.target_metric = p.target_metric
       WHERE UPPER(p_only_alerts) = 'N' OR p.exceeds_threshold = 'Y'
       ORDER BY p.period_start, f.force_name, p.model_name;
    RETURN l_rc;
  END get_forecasts;

  FUNCTION get_model_comparison RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    OPEN l_rc FOR
      SELECT model_name, test_period, mae, rmse, mape_pct, is_selected, created_at
        FROM model_evaluations ORDER BY mae;
    RETURN l_rc;
  END get_model_comparison;

  PROCEDURE print_forecast_warnings IS
    CURSOR c_warn IS
      SELECT f.force_name, p.period_start, p.predicted_value, p.threshold_value
        FROM predictions p
        JOIN police_forces f ON f.police_force_code = p.police_force_code
        JOIN model_evaluations e ON e.model_name = p.model_name AND e.is_selected = 'Y'
       WHERE p.exceeds_threshold = 'Y'
       ORDER BY p.period_start, p.predicted_value - p.threshold_value DESC;
    l_n PLS_INTEGER := 0;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    DBMS_OUTPUT.PUT_LINE('Forecast warnings (selected model):');
    FOR w IN c_warn LOOP
      l_n := l_n + 1;
      DBMS_OUTPUT.PUT_LINE('  ! ' || RPAD(w.force_name, 24) || ' week of ' || TO_CHAR(w.period_start, 'DD-Mon-YYYY') ||
                           '  predicted ' || LPAD(ROUND(w.predicted_value), 4) ||
                           '  threshold ' || LPAD(ROUND(w.threshold_value), 4));
    END LOOP;
    IF l_n = 0 THEN DBMS_OUTPUT.PUT_LINE('  none - all forecasts are below their thresholds.'); END IF;
  END print_forecast_warnings;
END pkg_prediction;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_chat AS
  -- Returns the cleaned SQL if it is safe, otherwise raises -20050.
  FUNCTION validate_ai_sql (p_sql IN VARCHAR2) RETURN VARCHAR2;
  -- Comma separated list of the views the chatbot may use
  FUNCTION allowed_views RETURN VARCHAR2;
  PROCEDURE log_question (p_question IN VARCHAR2, p_sql IN VARCHAR2, p_answer IN VARCHAR2, p_status IN VARCHAR2);
  FUNCTION  get_history (p_limit IN PLS_INTEGER DEFAULT 50) RETURN SYS_REFCURSOR;
END pkg_chat;
/

CREATE OR REPLACE PACKAGE BODY pkg_chat AS

  FUNCTION allowed_views RETURN VARCHAR2 IS
    l_list VARCHAR2(4000);
  BEGIN
    SELECT LISTAGG(view_name, ',') WITHIN GROUP (ORDER BY view_name) INTO l_list
      FROM user_views WHERE view_name LIKE 'V\_AI\_%' ESCAPE '\';
    RETURN l_list;
  END allowed_views;

  FUNCTION validate_ai_sql (p_sql IN VARCHAR2) RETURN VARCHAR2 IS
    l_sql   VARCHAR2(32767);
    l_up    VARCHAR2(32767);
    l_obj   VARCHAR2(200);
    l_pos   PLS_INTEGER := 1;
    l_allow VARCHAR2(4000);
  BEGIN
    pkg_security.require_role('ADMIN,DATA_OFFICER,ANALYST');
    l_sql := TRIM(REGEXP_REPLACE(p_sql, '(^```(sql)?|```$)', '', 1, 0, 'i'));
    l_sql := RTRIM(TRIM(l_sql), ';' || CHR(10) || CHR(13) || ' ');
    l_up  := UPPER(l_sql);

    IF l_sql IS NULL THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'No SQL was generated.');
    END IF;
    IF NOT REGEXP_LIKE(l_up, '^(SELECT|WITH)\s') THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'Only SELECT queries are allowed.');
    END IF;
    IF INSTR(l_sql, ';') > 0 OR INSTR(l_sql, '--') > 0 OR INSTR(l_sql, '/*') > 0 THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'Multiple statements or comments are not allowed.');
    END IF;
    IF REGEXP_LIKE(l_up, '(^|[^A-Z_])(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|TRUNCATE|GRANT|REVOKE|EXECUTE|EXEC|BEGIN|DECLARE|COMMIT|ROLLBACK|CALL|LOCK|FOR\s+UPDATE)([^A-Z_]|$)') THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'The query contains a forbidden keyword: the assistant may only read data.');
    END IF;
    IF REGEXP_LIKE(l_up, '(DBMS_|UTL_|SYS\.|DBA_|ALL_|USER_|V\$|GV\$|@)') THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'System packages, dictionary views and database links are not allowed.');
    END IF;

    -- every object after FROM / JOIN must be one of the V_AI_ views
    -- (names of the query's own WITH-blocks are allowed too)
    l_allow := ',' || allowed_views || ',';
    l_pos := 1;
    LOOP
      l_obj := REGEXP_SUBSTR(l_up, '(^WITH|,)\s*([A-Z_][A-Z0-9_]*)\s+AS\s*\(', l_pos, 1, NULL, 2);
      EXIT WHEN l_obj IS NULL;
      l_allow := l_allow || l_obj || ',';
      l_pos := REGEXP_INSTR(l_up, '(^WITH|,)\s*([A-Z_][A-Z0-9_]*)\s+AS\s*\(', l_pos, 1, 1);
    END LOOP;
    -- EXTRACT(MONTH FROM col) uses FROM without a table: hide it from the scan
    l_up  := REGEXP_REPLACE(l_up, 'EXTRACT\s*\([^)]*\)', 'EXTRACT()');
    l_pos := 1;
    LOOP
      l_obj := REGEXP_SUBSTR(l_up, '(FROM|JOIN)\s+("?[A-Z0-9_$#."]+"?)', l_pos, 1, NULL, 2);
      EXIT WHEN l_obj IS NULL;
      l_obj := REPLACE(REPLACE(l_obj, '"'), 'RSAMS.');
      IF l_obj <> 'DUAL' AND INSTR(l_allow, ',' || l_obj || ',') = 0 THEN
        pkg_err.raise_error(pkg_err.c_chat_blocked,
          'Object "' || l_obj || '" is not available to the assistant. Allowed: ' || allowed_views || '.');
      END IF;
      l_pos := REGEXP_INSTR(l_up, '(FROM|JOIN)\s+("?[A-Z0-9_$#."]+"?)', l_pos, 1, 1);
    END LOOP;
    IF INSTR(l_up, 'V_AI_') = 0 THEN
      pkg_err.raise_error(pkg_err.c_chat_blocked, 'The query must read from the V_AI_ views.');
    END IF;
    RETURN l_sql;
  END validate_ai_sql;

  PROCEDURE log_question (p_question IN VARCHAR2, p_sql IN VARCHAR2, p_answer IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    pkg_security.require_role('ADMIN,DATA_OFFICER,ANALYST');
    INSERT INTO chat_log (username, question, generated_sql, answer, status)
    VALUES (pkg_security.current_username, SUBSTR(p_question, 1, 1000), SUBSTR(p_sql, 1, 4000),
            SUBSTR(p_answer, 1, 4000), UPPER(p_status));
    COMMIT;
  END log_question;

  FUNCTION get_history (p_limit IN PLS_INTEGER DEFAULT 50) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,DATA_OFFICER,ANALYST');
    OPEN l_rc FOR
      SELECT chat_id, username, question, generated_sql, answer, status, asked_at
        FROM chat_log
       WHERE username = pkg_security.current_username OR pkg_security.current_role = 'ADMIN'
       ORDER BY chat_id DESC FETCH FIRST p_limit ROWS ONLY;
    RETURN l_rc;
  END get_history;
END pkg_chat;
/
