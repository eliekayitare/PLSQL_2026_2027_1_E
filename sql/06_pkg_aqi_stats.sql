-- =====================================================================
-- 06_pkg_aqi_stats.sql     
--   pkg_aqi    air quality level of a PM2.5 value, and the health advice for an area
--   pkg_stats  hourly averages per area (cursor + BULK COLLECT + FORALL) and threshold changes
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_aqi AS
  FUNCTION category_of     (p_pm25    IN NUMBER) RETURN NUMBER;     
  FUNCTION advice_for_area (p_area_id IN NUMBER) RETURN VARCHAR2;   
END pkg_aqi;
/

CREATE OR REPLACE PACKAGE BODY pkg_aqi AS

  FUNCTION category_of (p_pm25 IN NUMBER) RETURN NUMBER IS
    v_id  aqi_categories.category_id%TYPE;
  BEGIN
    SELECT category_id
      INTO v_id
      FROM aqi_categories
     WHERE pm25_min = (SELECT MAX(pm25_min) FROM aqi_categories WHERE pm25_min <= p_pm25);
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20004, 'No air quality level exists for PM2.5 value ' || p_pm25 || '.');
  END category_of;

  FUNCTION advice_for_area (p_area_id IN NUMBER) RETURN VARCHAR2 IS
    v_text  VARCHAR2(500);
  BEGIN
    SELECT c.category_name || ' (' || h.avg_pm25 || ' ug/m3, hour of ' ||
           TO_CHAR(h.hour_start, 'DD-MON HH24:MI') || '): ' || c.health_advice
      INTO v_text
      FROM hourly_area_stats h
      JOIN aqi_categories c ON c.category_id = h.category_id
     WHERE h.area_id = p_area_id
       AND h.hour_start = (SELECT MAX(hour_start) FROM hourly_area_stats WHERE area_id = p_area_id);
    RETURN v_text;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'No data for area ' || p_area_id || '.';
  END advice_for_area;

END pkg_aqi;
/

CREATE OR REPLACE PACKAGE pkg_stats AS
  PROCEDURE build_hourly_stats (p_user_id IN NUMBER);
  PROCEDURE change_threshold   (p_user_id IN NUMBER, p_category_id IN NUMBER, p_new_min IN NUMBER);
END pkg_stats;
/

CREATE OR REPLACE PACKAGE BODY pkg_stats AS

  PROCEDURE build_hourly_stats (p_user_id IN NUMBER) IS

    CURSOR c_hours IS
      SELECT a.area_id, a.hour_start, a.avg_pm25, a.n
        FROM (SELECT area_id,
    TRUNC(reading_time_local, 'HH24') AS hour_start,
  ROUND(AVG(pm25), 2)  AS avg_pm25,
  COUNT(*)   AS n
  FROM air_readings
   GROUP BY area_id, TRUNC(reading_time_local, 'HH24')) a
       WHERE NOT EXISTS (SELECT 1
    FROM hourly_area_stats h
    WHERE h.area_id    = a.area_id
     AND h.hour_start = a.hour_start)
       ORDER BY a.hour_start, a.area_id;

    TYPE t_num  IS TABLE OF NUMBER;
    TYPE t_date IS TABLE OF DATE;
    v_area  t_num;
    v_hour  t_date;
    v_avg   t_num;
    v_n     t_num;

    v_added   NUMBER := 0;
    v_alerts_before  NUMBER;
    v_alerts_after   NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'BUILD_STATS');

    SELECT COUNT(*) INTO v_alerts_before FROM alerts;

    OPEN c_hours;
    LOOP
      FETCH c_hours BULK COLLECT INTO v_area, v_hour, v_avg, v_n LIMIT 1000;
      EXIT WHEN v_area.COUNT = 0;

      FORALL i IN 1 .. v_area.COUNT
        INSERT INTO hourly_area_stats (area_id, hour_start, avg_pm25, reading_count)
        VALUES (v_area(i), v_hour(i), v_avg(i), v_n(i));

      v_added := v_added + v_area.COUNT;
    END LOOP;
    CLOSE c_hours;
    COMMIT;

    SELECT COUNT(*) INTO v_alerts_after FROM alerts;
    DBMS_OUTPUT.PUT_LINE('Hourly statistics added ............ ' || TO_CHAR(v_added, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Alerts created by the trigger ...... ' || TO_CHAR(v_alerts_after - v_alerts_before, 'FM999,999,990'));
  END build_hourly_stats;

  PROCEDURE change_threshold (p_user_id IN NUMBER, p_category_id IN NUMBER, p_new_min IN NUMBER) IS
    v_level     aqi_categories.alert_level%TYPE;
    v_prev_min  NUMBER;
    v_next_min  NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'EDIT_THRESHOLD');

    BEGIN
      SELECT alert_level INTO v_level FROM aqi_categories WHERE category_id = p_category_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'Category ' || p_category_id || ' does not exist.');
    END;

    IF v_level = 1 THEN
      RAISE_APPLICATION_ERROR(-20004, 'The first level always starts at 0 and cannot be changed.');
    END IF;

    SELECT pm25_min INTO v_prev_min FROM aqi_categories WHERE alert_level = v_level - 1;
    SELECT MIN(pm25_min) INTO v_next_min FROM aqi_categories WHERE alert_level = v_level + 1;

    IF p_new_min <= v_prev_min OR (v_next_min IS NOT NULL AND p_new_min >= v_next_min) THEN
      RAISE_APPLICATION_ERROR(-20004, 'The threshold must stay above ' || v_prev_min ||
      ' and below ' || NVL(TO_CHAR(v_next_min), 'the maximum') || '.');
    END IF;

    UPDATE aqi_categories SET pm25_min = p_new_min WHERE category_id = p_category_id;

    UPDATE aqi_categories
       SET range_text = TO_CHAR(v_prev_min, 'FM990.0') || ' - ' || TO_CHAR(p_new_min - 0.1, 'FM990.0')
     WHERE alert_level = v_level - 1;
    UPDATE aqi_categories
       SET range_text = TO_CHAR(p_new_min, 'FM990.0') ||
        CASE WHEN v_next_min IS NULL THEN ' and above'
        ELSE ' - ' || TO_CHAR(v_next_min - 0.1, 'FM990.0') END
     WHERE category_id = p_category_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Level ' || v_level || ' now starts at ' || p_new_min || '.');
  END change_threshold;

END pkg_stats;
/


