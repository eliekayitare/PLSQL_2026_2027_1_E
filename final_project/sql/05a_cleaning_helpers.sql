-- =============================================================
-- Final Project | Phase 5a : cleaning_helpers_pkg
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : small validation helpers used by the cleaning package
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE cleaning_helpers_pkg AS
  FUNCTION is_num(p IN VARCHAR2) RETURN BOOLEAN;
  FUNCTION is_date(p IN VARCHAR2) RETURN BOOLEAN;
  FUNCTION num_or_null(p IN VARCHAR2) RETURN NUMBER;
  FUNCTION check_row(p IN stg_earthquakes%ROWTYPE) RETURN VARCHAR2;
  FUNCTION grid_name(p_lat IN NUMBER, p_lon IN NUMBER) RETURN VARCHAR2;
END cleaning_helpers_pkg;
/

CREATE OR REPLACE PACKAGE BODY cleaning_helpers_pkg AS

  FUNCTION is_num(p IN VARCHAR2) RETURN BOOLEAN IS
    v NUMBER;
  BEGIN
    v := TO_NUMBER(p);
    RETURN TRUE;
  EXCEPTION WHEN OTHERS THEN
    RETURN FALSE;
  END is_num;

  FUNCTION is_date(p IN VARCHAR2) RETURN BOOLEAN IS
    v DATE;
  BEGIN
    v := TO_DATE(p, 'YYYY-MM-DD');
    RETURN TRUE;
  EXCEPTION WHEN OTHERS THEN
    RETURN FALSE;
  END is_date;

  FUNCTION num_or_null(p IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF p IS NULL OR NOT is_num(p) THEN
      RETURN NULL;
    END IF;
    RETURN TO_NUMBER(p);
  END num_or_null;

  -- Returns NULL if the row is valid, otherwise the reject reason
  FUNCTION check_row(p IN stg_earthquakes%ROWTYPE) RETURN VARCHAR2 IS
  BEGIN
    IF p.usgs_id IS NULL THEN
      RETURN 'missing usgs_id';
    ELSIF p.eq_date IS NULL OR NOT is_date(p.eq_date) THEN
      RETURN 'invalid date';
    ELSIF p.lat IS NULL OR p.lon IS NULL
       OR NOT is_num(p.lat) OR NOT is_num(p.lon) THEN
      RETURN 'invalid latitude or longitude';
    ELSIF TO_NUMBER(p.lat) NOT BETWEEN -90 AND 90 THEN
      RETURN 'latitude out of range';
    ELSIF TO_NUMBER(p.lon) NOT BETWEEN -180 AND 180 THEN
      RETURN 'longitude out of range';
    ELSIF p.magnitude IS NULL OR NOT is_num(p.magnitude) THEN
      RETURN 'invalid magnitude';
    ELSIF TO_NUMBER(p.magnitude) NOT BETWEEN 0 AND 10 THEN
      RETURN 'magnitude out of range 0-10';
    ELSIF p.depth_km IS NOT NULL AND NOT is_num(p.depth_km) THEN
      RETURN 'invalid depth';
    ELSIF p.depth_km IS NOT NULL AND TO_NUMBER(p.depth_km) < 0 THEN
      RETURN 'negative depth';
    END IF;
    RETURN NULL;
  END check_row;

  -- 10 degree grid region name, e.g. LAT 0 TO 10 / LON 100 TO 110
  FUNCTION grid_name(p_lat IN NUMBER, p_lon IN NUMBER) RETURN VARCHAR2 IS
    v_lat NUMBER := FLOOR(p_lat / 10) * 10;
    v_lon NUMBER := FLOOR(p_lon / 10) * 10;
  BEGIN
    RETURN 'LAT ' || v_lat || ' TO ' || (v_lat + 10) ||
           ' / LON ' || v_lon || ' TO ' || (v_lon + 10);
  END grid_name;

END cleaning_helpers_pkg;
/

SHOW ERRORS