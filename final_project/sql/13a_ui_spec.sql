-- =============================================================
-- Final Project | Phase 13a : quake_ui_pkg (specification)
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : interface Option B, one procedure per user action
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE quake_ui_pkg AS
  PROCEDURE show_menu(p_user IN VARCHAR2);
  PROCEDURE view_alerts(p_user IN VARCHAR2, p_status IN VARCHAR2 DEFAULT 'OPEN');
  PROCEDURE acknowledge_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER,
                              p_note IN VARCHAR2);
  PROCEDURE close_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER);
  PROCEDURE add_event(p_user IN VARCHAR2, p_usgs_id IN VARCHAR2, p_date IN DATE,
                      p_lat IN NUMBER, p_lon IN NUMBER, p_depth IN NUMBER,
                      p_magnitude IN NUMBER, p_mag_type IN VARCHAR2,
                      p_location IN VARCHAR2);
  PROCEDURE top_regions(p_user IN VARCHAR2, p_n IN NUMBER DEFAULT 10);
  PROCEDURE events_per_decade(p_user IN VARCHAR2);
  PROCEDURE run_prediction(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER);
  PROCEDURE next_month_risk(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER);
  PROCEDURE set_threshold(p_user IN VARCHAR2, p_level IN VARCHAR2,
                          p_min IN NUMBER, p_max IN NUMBER);
  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_target IN VARCHAR2);
  PROCEDURE view_audit_log(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 10);
END quake_ui_pkg;
/

SHOW ERRORS