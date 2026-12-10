-- =============================================================
-- Final Project | Phase 12b : prediction_pkg
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : use the saved prediction in the system: flag the regions
--           expected to be above their normal level next month
-- Needs   : 11a model_results, the 11 notebook run, 12a region_warnings
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE prediction_pkg AS
  e_no_model        EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_no_model, -20401);
  e_no_predictions  EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_no_predictions, -20402);

  FUNCTION best_method RETURN VARCHAR2;
  PROCEDURE generate_warnings(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER);
  PROCEDURE show_warnings(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER);
END prediction_pkg;
/

CREATE OR REPLACE PACKAGE BODY prediction_pkg AS

  -- Months used to work out the "normal" monthly level of a region
  c_first     CONSTANT NUMBER := 198001;
  c_last      CONSTANT NUMBER := 202604;
  -- A region is flagged when the forecast is at least this many times normal
  c_elevated  CONSTANT NUMBER := 1.5;
  c_high      CONSTANT NUMBER := 2;

  TYPE t_rec IS RECORD (
    region_id  NUMBER,
    predicted  NUMBER,
    normal     NUMBER,
    ratio      NUMBER,
    risk       VARCHAR2(10)
  );
  TYPE t_tab IS TABLE OF t_rec;

  -- The method that had the smallest error in the notebook
  FUNCTION best_method RETURN VARCHAR2 IS
    v_method VARCHAR2(30);
  BEGIN
    SELECT method INTO v_method
    FROM   model_results
    WHERE  is_best = 'Y'
    FETCH FIRST 1 ROW ONLY;
    RETURN v_method;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20401,
        'No model results found. Run the 11_ml_prediction notebook first.');
  END best_method;

  PROCEDURE generate_warnings(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER) IS
    v_tab     t_tab;
    v_method  VARCHAR2(30);
    v_months  NUMBER;
    v_preds   NUMBER;
    v_count   NUMBER;
  BEGIN
    security_pkg.check_access(p_user, 'RUN_PREDICTION');

    v_method := best_method;
    v_months := (TRUNC(c_last / 100) - TRUNC(c_first / 100)) * 12
                + MOD(c_last, 100) - MOD(c_first, 100) + 1;

    SELECT COUNT(*) INTO v_preds
    FROM   predictions
    WHERE  target_year = p_year AND target_month = p_month AND method = v_method;

    IF v_preds = 0 THEN
      RAISE_APPLICATION_ERROR(-20402,
        'No ' || v_method || ' predictions for ' || p_year || '-'
        || LPAD(p_month, 2, '0') || '. Run the notebook first.');
    END IF;

    -- Forecast compared with the normal monthly level of each region
    SELECT region_id,
           predicted_count,
           ROUND(normal_count, 2),
           ROUND(predicted_count / normal_count, 2),
           CASE WHEN predicted_count / normal_count >= c_high
                THEN 'HIGH' ELSE 'ELEVATED' END
    BULK COLLECT INTO v_tab
    FROM (
      SELECT p.region_id,
             p.predicted_count,
             n.total_events / v_months AS normal_count
      FROM   predictions p
      JOIN  (SELECT region_id, SUM(event_count) AS total_events
             FROM   monthly_region_counts
             WHERE  count_year * 100 + count_month BETWEEN c_first AND c_last
             GROUP  BY region_id) n
             ON n.region_id = p.region_id
      WHERE  p.target_year  = p_year
      AND    p.target_month = p_month
      AND    p.method       = v_method
    )
    WHERE normal_count > 0
    AND   predicted_count / normal_count >= c_elevated;

    -- Replace the warnings of this month, then save the new ones
    DELETE FROM region_warnings
    WHERE  target_year = p_year AND target_month = p_month;

    FORALL i IN 1 .. v_tab.COUNT
      INSERT INTO region_warnings
        (region_id, target_year, target_month, method,
         predicted_count, normal_count, ratio, risk_level, created_by)
      VALUES
        (v_tab(i).region_id, p_year, p_month, v_method,
         v_tab(i).predicted, v_tab(i).normal, v_tab(i).ratio, v_tab(i).risk, p_user);

    v_count := v_tab.COUNT;
    -- History: who ran it, what it did and when
    INSERT INTO audit_log (table_name, action, record_id, changed_by, new_value)
    VALUES ('REGION_WARNINGS', 'INSERT',
            p_year || '-' || LPAD(p_month, 2, '0'), p_user,
            v_count || ' warnings, method ' || v_method);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Method used     : ' || v_method);
    DBMS_OUTPUT.PUT_LINE('Warnings created: ' || v_count);
  END generate_warnings;

  PROCEDURE show_warnings(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER) IS
    v_count NUMBER := 0;
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_REPORTS');

    DBMS_OUTPUT.PUT_LINE('Regions expected above normal in '
                         || p_year || '-' || LPAD(p_month, 2, '0'));
    DBMS_OUTPUT.PUT_LINE(RPAD('REGION', 36) || RPAD('RISK', 10)
                         || LPAD('PREDICTED', 10) || LPAD('NORMAL', 10) || LPAD('RATIO', 8));

    FOR rec IN (SELECT r.region_name, rw.risk_level, rw.predicted_count,
                       rw.normal_count, rw.ratio
                FROM   region_warnings rw
                JOIN   regions r ON r.region_id = rw.region_id
                WHERE  rw.target_year = p_year AND rw.target_month = p_month
                ORDER  BY rw.ratio DESC) LOOP
      v_count := v_count + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(rec.region_name, 36) || RPAD(rec.risk_level, 10)
                           || LPAD(TO_CHAR(rec.predicted_count, 'FM99990.00'), 10)
                           || LPAD(TO_CHAR(rec.normal_count, 'FM99990.00'), 10)
                           || LPAD(TO_CHAR(rec.ratio, 'FM990.00'), 8));
    END LOOP;

    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No warnings found. Run generate_warnings first, '
                           || 'or no region is expected above normal.');
    END IF;
  END show_warnings;

END prediction_pkg;
/

SHOW ERRORS