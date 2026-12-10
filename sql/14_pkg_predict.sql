-- =====================================================================
-- 14_pkg_predict.sql        
-- Uses the predictions (table PREDICTIONS, filled by Python) to WARN users, inside Oracle:
--   pkg_predict.warn_area   any user: what to expect tomorrow in an area, hour by hour
--   pkg_predict.create_predicted_alerts officer/admin: opens an early-warning alert (source PREDICTED)
--  or every area that is predicted to reach an alert level and has no open alert yet (the rule: one open alert per area)
-- =====================================================================

CREATE OR REPLACE VIEW v_predicted_warnings AS           
SELECT p.area_id, s.sector_name, s.district_name, p.target_hour, p.predicted_pm25,
       c.category_name, c.alert_level, p.method
  FROM predictions p
  JOIN aqi_categories c ON c.category_id = p.category_id
  JOIN grid_areas a     ON a.area_id   = p.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code
 WHERE c.alert_level >= 4;

CREATE OR REPLACE VIEW v_ai_predictions AS              
SELECT p.area_id, s.sector_name, s.district_name, p.target_hour, p.predicted_pm25,
       c.category_name, c.alert_level, p.method
  FROM predictions p
  JOIN aqi_categories c ON c.category_id = p.category_id
  JOIN grid_areas a     ON a.area_id     = p.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code;

CREATE OR REPLACE PACKAGE pkg_predict AS
  PROCEDURE warn_area   (p_user_id IN NUMBER, p_area_id IN NUMBER);
  PROCEDURE create_predicted_alerts (p_user_id IN NUMBER);
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS

  PROCEDURE warn_area (p_user_id IN NUMBER, p_area_id IN NUMBER) IS

    CURSOR c_pred IS                                 
      SELECT p.target_hour, p.predicted_pm25, c.category_name, c.alert_level, c.health_advice
        FROM predictions p
        JOIN aqi_categories c ON c.category_id = p.category_id
       WHERE p.area_id = p_area_id
       ORDER BY p.target_hour;

    v_where    VARCHAR2(200);
    v_day   TIMESTAMP;
    v_found NUMBER := 0;
    v_warnings NUMBER := 0;
    v_advice   VARCHAR2(300);
    v_worst    NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_AIR_QUALITY');

    BEGIN
      SELECT NVL(s.sector_name || ' (' || s.district_name || ')', 'unknown place')
        INTO v_where
        FROM grid_areas a
        LEFT JOIN sectors s ON s.sector_code = a.sector_code
       WHERE a.area_id = p_area_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'Area ' || p_area_id || ' does not exist.');
    END;

    SELECT MIN(target_hour) INTO v_day FROM predictions WHERE area_id = p_area_id;
    IF v_day IS NULL THEN
      DBMS_OUTPUT.PUT_LINE('No prediction is available for area ' || p_area_id || ' - ' || v_where || '.');
      RETURN;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Early warning for area ' || p_area_id || ' - ' || v_where ||
     ', ' || TO_CHAR(v_day, 'DY DD-MON-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH') || ':');
    FOR r IN c_pred LOOP
      v_found := v_found + 1;
      IF r.alert_level >= pkg_rules.c_alert_level THEN
        v_warnings := v_warnings + 1;
        DBMS_OUTPUT.PUT_LINE('   ' || TO_CHAR(r.target_hour, 'HH24:MI') || '  expected ' ||
        TO_CHAR(r.predicted_pm25, 'FM990.0') || ' ug/m3  ' || r.category_name);
        IF r.alert_level > v_worst THEN
          v_worst := r.alert_level;
          v_advice := r.health_advice;
        END IF;
      END IF;
    END LOOP;

    IF v_warnings = 0 THEN
      DBMS_OUTPUT.PUT_LINE(' No hour is expected to reach an alert level (' || v_found || ' hours checked).');
    ELSE
      DBMS_OUTPUT.PUT_LINE('   ' || v_warnings || ' of ' || v_found || ' hours are expected to be Unhealthy or worse.');
      DBMS_OUTPUT.PUT_LINE('   Advice: ' || v_advice);
    END IF;
  END warn_area;


  PROCEDURE create_predicted_alerts (p_user_id IN NUMBER) IS

    CURSOR c_risk IS                               
   SELECT p.area_id, MAX(p.predicted_pm25) AS worst
  FROM predictions p
 JOIN aqi_categories c ON c.category_id = p.category_id
  WHERE c.alert_level >= pkg_rules.c_alert_level
  GROUP BY p.area_id
  ORDER BY p.area_id;

    v_open   NUMBER;
    v_created  NUMBER := 0;
    v_skipped  NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'OPEN_ALERT');

    FOR r IN c_risk LOOP
      SELECT COUNT(*) INTO v_open FROM alerts WHERE area_id = r.area_id AND status <> 'CLOSED';
      IF v_open = 0 THEN
    INSERT INTO alerts (area_id, category_id, avg_pm25, source)
     VALUES (r.area_id, pkg_aqi.category_of(r.worst), r.worst, 'PREDICTED');
      v_created := v_created + 1;
      ELSE
        v_skipped := v_skipped + 1;                
      END IF;
    END LOOP;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Early-warning alerts created (source PREDICTED) ... ' || v_created);
    DBMS_OUTPUT.PUT_LINE('Areas skipped, they already have an open alert .... ' || v_skipped);
  END create_predicted_alerts;

END pkg_predict;
/


