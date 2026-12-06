-- =============================================================
-- Clean Water Access Tracker
-- File   : 03_pkg_rules.sql
-- Purpose: All business rule limits in one package.
--          To change a rule live: change the number, press F5.
-- Rules  : R1 time to get water 0..600 minutes
--          R2 every household/project is in a real district
--          R3 water source must be an allowed type
--          R5 projects only in flagged districts (> 30% unsafe)
--          R6 families > 0 and end date not before start date
-- =============================================================
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_max_minutes      CONSTANT NUMBER := 600;
  c_min_hh_size      CONSTANT NUMBER := 1;
  c_max_hh_size      CONSTANT NUMBER := 50;
  c_unsafe_flag_pct  CONSTANT NUMBER := 30;
  c_min_families     CONSTANT NUMBER := 1;
  c_max_age          CONSTANT NUMBER := 97;
  c_dhs_on_premises  CONSTANT NUMBER := 996;
  c_dhs_dont_know    CONSTANT NUMBER := 998;

  PROCEDURE check_minutes(p_minutes NUMBER);
  PROCEDURE check_district(p_district_id NUMBER);
  PROCEDURE check_source(p_source_code NUMBER);
  PROCEDURE check_flagged(p_district_id NUMBER);
  PROCEDURE check_families(p_families NUMBER);
  PROCEDURE check_dates(p_start DATE, p_end DATE);
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

  PROCEDURE check_minutes(p_minutes NUMBER) IS
    e_bad_minutes EXCEPTION;
  BEGIN
    IF p_minutes < 0 OR p_minutes > c_max_minutes THEN
      RAISE e_bad_minutes;
    END IF;
  EXCEPTION
    WHEN e_bad_minutes THEN
      RAISE_APPLICATION_ERROR(-20011,
        'Rule R1: time to get water must be between 0 and ' || c_max_minutes ||
        ' minutes. You gave ' || p_minutes || '.');
  END check_minutes;

  PROCEDURE check_district(p_district_id NUMBER) IS
    v_count NUMBER;
    e_no_district EXCEPTION;
  BEGIN
    SELECT COUNT(*) INTO v_count
    FROM districts
    WHERE district_id = p_district_id;

    IF v_count = 0 THEN
      RAISE e_no_district;
    END IF;
  EXCEPTION
    WHEN e_no_district THEN
      RAISE_APPLICATION_ERROR(-20012,
        'Rule R2: district ' || p_district_id || ' does not exist.');
  END check_district;

  PROCEDURE check_source(p_source_code NUMBER) IS
    v_count NUMBER;
    e_bad_source EXCEPTION;
  BEGIN
    SELECT COUNT(*) INTO v_count
    FROM water_sources
    WHERE source_code = p_source_code;

    IF v_count = 0 THEN
      RAISE e_bad_source;
    END IF;
  EXCEPTION
    WHEN e_bad_source THEN
      RAISE_APPLICATION_ERROR(-20013,
        'Rule R3: water source ' || p_source_code || ' is not an allowed type.');
  END check_source;

  PROCEDURE check_flagged(p_district_id NUMBER) IS
    v_flag  CHAR(1);
    v_pct   NUMBER;
    v_name  VARCHAR2(40);
    e_not_flagged EXCEPTION;
  BEGIN
    SELECT is_flagged, unsafe_water_pct, district_name
    INTO v_flag, v_pct, v_name
    FROM districts
    WHERE district_id = p_district_id;

    IF v_flag = 'N' THEN
      RAISE e_not_flagged;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20012,
        'Rule R2: district ' || p_district_id || ' does not exist.');
    WHEN e_not_flagged THEN
      RAISE_APPLICATION_ERROR(-20015,
        'Rule R5: ' || v_name || ' is not flagged. Only ' || v_pct ||
        '% of homes use unsafe water. Projects need more than ' ||
        c_unsafe_flag_pct || '%.');
  END check_flagged;

  PROCEDURE check_families(p_families NUMBER) IS
    e_bad_families EXCEPTION;
  BEGIN
    IF p_families IS NULL OR p_families < c_min_families THEN
      RAISE e_bad_families;
    END IF;
  EXCEPTION
    WHEN e_bad_families THEN
      RAISE_APPLICATION_ERROR(-20016,
        'Rule R6: families to serve must be at least ' || c_min_families || '.');
  END check_families;

  PROCEDURE check_dates(p_start DATE, p_end DATE) IS
    e_bad_dates EXCEPTION;
  BEGIN
    IF p_start IS NULL OR p_end < p_start THEN
      RAISE e_bad_dates;
    END IF;
  EXCEPTION
    WHEN e_bad_dates THEN
      RAISE_APPLICATION_ERROR(-20017,
        'Rule R6: start date is required and end date cannot be before start date.');
  END check_dates;

END pkg_rules;
/

