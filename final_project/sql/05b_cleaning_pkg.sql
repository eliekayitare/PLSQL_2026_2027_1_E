-- =============================================================
-- Final Project | Phase 5b : cleaning_pkg
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : clean stg_earthquakes into earthquake_events,
--           keep rejected rows with the reason, write a load report
-- Needs   : 05a_cleaning_helpers.sql compiled first
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE cleaning_pkg AS
  e_cleaning_failed EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_cleaning_failed, -20001);
  PROCEDURE run_cleaning;
END cleaning_pkg;
/

CREATE OR REPLACE PACKAGE BODY cleaning_pkg AS

  c_batch CONSTANT PLS_INTEGER := 5000;

  TYPE t_stg   IS TABLE OF stg_earthquakes%ROWTYPE;
  TYPE t_evt   IS TABLE OF earthquake_events%ROWTYPE;
  TYPE t_rej   IS TABLE OF rejected_rows%ROWTYPE;
  TYPE t_idmap IS TABLE OF NUMBER INDEX BY VARCHAR2(200);

  g_regions   t_idmap;
  g_magtypes  t_idmap;

  FUNCTION get_region(p_name IN VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    IF g_regions.EXISTS(p_name) THEN
      RETURN g_regions(p_name);
    END IF;
    INSERT INTO regions (region_name) VALUES (p_name)
    RETURNING region_id INTO v_id;
    g_regions(p_name) := v_id;
    RETURN v_id;
  END get_region;

  PROCEDURE ensure_mag_type(p_code IN VARCHAR2) IS
  BEGIN
    IF NOT g_magtypes.EXISTS(p_code) THEN
      INSERT INTO magnitude_types (mag_type_code, description)
      VALUES (p_code, 'Magnitude type ' || p_code);
      g_magtypes(p_code) := 1;
    END IF;
  END ensure_mag_type;

  PROCEDURE run_cleaning IS
    CURSOR c_stg IS SELECT * FROM stg_earthquakes ORDER BY stg_id;
    v_rows      t_stg;
    v_events    t_evt := t_evt();
    v_rejects   t_rej := t_rej();
    v_ev        earthquake_events%ROWTYPE;
    v_rj        rejected_rows%ROWTYPE;
    v_empty_ev  earthquake_events%ROWTYPE;
    v_empty_rj  rejected_rows%ROWTYPE;
    v_reason    VARCHAR2(200);
    v_code      VARCHAR2(10);
    v_read      NUMBER := 0;
    v_loaded    NUMBER := 0;
    v_rejected  NUMBER := 0;
    v_ids       t_idmap;
  BEGIN
    g_regions.DELETE;
    g_magtypes.DELETE;
    DELETE FROM alerts;
    DELETE FROM monthly_region_counts;
    DELETE FROM predictions;
    DELETE FROM earthquake_events;
    DELETE FROM rejected_rows;
    DELETE FROM regions;
    DELETE FROM magnitude_types;
    COMMIT;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT c_batch;
      EXIT WHEN v_rows.COUNT = 0;

      v_events.DELETE;
      v_rejects.DELETE;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_read   := v_read + 1;
        v_reason := cleaning_helpers_pkg.check_row(v_rows(i));

        IF v_reason IS NULL AND v_ids.EXISTS(v_rows(i).usgs_id) THEN
          v_reason := 'duplicate usgs_id';
        END IF;

        IF v_reason IS NULL THEN
          v_ids(v_rows(i).usgs_id) := 1;

          v_ev := v_empty_ev;
          v_ev.usgs_id    := v_rows(i).usgs_id;
          v_ev.event_date := TO_DATE(v_rows(i).eq_date, 'YYYY-MM-DD');
          v_ev.latitude   := TO_NUMBER(v_rows(i).lat);
          v_ev.longitude  := TO_NUMBER(v_rows(i).lon);

          IF v_rows(i).depth_km IS NULL THEN
            v_ev.depth_km      := NULL;
            v_ev.depth_missing := 'Y';
          ELSE
            v_ev.depth_km      := TO_NUMBER(v_rows(i).depth_km);
            v_ev.depth_missing := 'N';
          END IF;

          v_ev.magnitude        := TO_NUMBER(v_rows(i).magnitude);
          v_ev.magnitude_class  := v_rows(i).magnitude_class;
          v_ev.location_desc    := v_rows(i).location_desc;
          v_ev.review_status    := v_rows(i).review_status;
          v_ev.n_stations       := cleaning_helpers_pkg.num_or_null(v_rows(i).n_stations);
          v_ev.azimuthal_gap    := cleaning_helpers_pkg.num_or_null(v_rows(i).azimuthal_gap);
          v_ev.min_station_dist := cleaning_helpers_pkg.num_or_null(v_rows(i).min_station_dist);
          v_ev.rms              := cleaning_helpers_pkg.num_or_null(v_rows(i).rms);

          v_code := UPPER(TRIM(v_rows(i).mag_type));
          IF v_code IS NOT NULL THEN
            ensure_mag_type(v_code);
          END IF;
          v_ev.mag_type_code := v_code;

          v_ev.region_id := get_region(
            cleaning_helpers_pkg.grid_name(v_ev.latitude, v_ev.longitude));

          v_events.EXTEND;
          v_events(v_events.LAST) := v_ev;
        ELSE
          v_rj := v_empty_rj;
          v_rj.stg_id        := v_rows(i).stg_id;
          v_rj.usgs_id       := v_rows(i).usgs_id;
          v_rj.raw_date      := v_rows(i).eq_date;
          v_rj.raw_magnitude := v_rows(i).magnitude;
          v_rj.reject_reason := v_reason;
          v_rejects.EXTEND;
          v_rejects(v_rejects.LAST) := v_rj;
        END IF;
      END LOOP;

      FORALL i IN 1 .. v_events.COUNT
        INSERT INTO earthquake_events
          (usgs_id, event_date, latitude, longitude, depth_km, depth_missing,
           magnitude, mag_type_code, magnitude_class, region_id, location_desc,
           review_status, n_stations, azimuthal_gap, min_station_dist, rms)
        VALUES
          (v_events(i).usgs_id, v_events(i).event_date, v_events(i).latitude,
           v_events(i).longitude, v_events(i).depth_km, v_events(i).depth_missing,
           v_events(i).magnitude, v_events(i).mag_type_code, v_events(i).magnitude_class,
           v_events(i).region_id, v_events(i).location_desc, v_events(i).review_status,
           v_events(i).n_stations, v_events(i).azimuthal_gap,
           v_events(i).min_station_dist, v_events(i).rms);

      FORALL i IN 1 .. v_rejects.COUNT
        INSERT INTO rejected_rows (stg_id, usgs_id, raw_date, raw_magnitude, reject_reason)
        VALUES (v_rejects(i).stg_id, v_rejects(i).usgs_id, v_rejects(i).raw_date,
                v_rejects(i).raw_magnitude, v_rejects(i).reject_reason);

      v_loaded   := v_loaded   + v_events.COUNT;
      v_rejected := v_rejected + v_rejects.COUNT;
      COMMIT;
    END LOOP;
    CLOSE c_stg;

    INSERT INTO load_report (rows_read, rows_loaded, rows_rejected)
    VALUES (v_read, v_loaded, v_rejected);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Rows read    : ' || v_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded  : ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || v_rejected);
  EXCEPTION
    WHEN OTHERS THEN
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20001, 'Cleaning failed: ' || SQLERRM);
  END run_cleaning;

END cleaning_pkg;
/

SHOW ERRORS