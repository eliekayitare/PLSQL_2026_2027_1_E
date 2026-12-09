-- Q1: Which districts have the highest poverty rate?
CREATE OR REPLACE VIEW v_q1_poverty_by_district AS
SELECT d.district_name, p.province_name,
       COUNT(*) AS households,
       SUM(CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END) AS poor_households,
       ROUND(100 * AVG(CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END), 1) AS poverty_pct
FROM household_clean h
JOIN household_poverty_clean hp ON hp.household_id = h.household_id
JOIN district d ON d.district_id = h.district_id
JOIN province p ON p.province_id = d.province_id
GROUP BY d.district_name, p.province_name;

-- Q2: How do rural and urban households differ in clean water and grid electricity?
CREATE OR REPLACE VIEW v_q2_services_by_area AS
SELECT a.area_name,
       COUNT(*) AS households,
       ROUND(100 * AVG(w.is_clean), 1) AS clean_water_pct,
       ROUND(100 * AVG(CASE WHEN hs.electricity_type_id IN (1, 2) THEN 1 ELSE 0 END), 1) AS grid_electricity_pct
FROM household_clean h
JOIN household_service hs ON hs.household_id = h.household_id
JOIN water_source w ON w.water_source_id = hs.water_source_id
JOIN area_type a ON a.area_type_id = h.area_type_id
GROUP BY a.area_name;

-- Q3: Does the education of the household head relate to poverty?
CREATE OR REPLACE VIEW v_q3_education_head_poverty AS
SELECT e.education_level_id, e.education_name,
       COUNT(*) AS households,
       ROUND(100 * AVG(CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END), 1) AS poverty_pct
FROM eicv7_person ep
JOIN person_clean pc ON pc.person_id = TO_CHAR(ep.hhid) || '-' || TO_CHAR(ep.pid)
JOIN household_poverty_clean hp ON hp.household_id = pc.household_id
JOIN education_level e ON e.education_level_id = pc.education_level_id
WHERE ep.s1q2 = 1
GROUP BY e.education_level_id, e.education_name;

-- Q4: How does household size relate to poverty?
CREATE OR REPLACE VIEW v_q4_size_poverty AS
SELECT h.hh_size,
       COUNT(*) AS households,
       ROUND(100 * AVG(CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END), 1) AS poverty_pct
FROM household_clean h
JOIN household_poverty_clean hp ON hp.household_id = h.household_id
GROUP BY h.hh_size;

-- Q5: What water sources do poor households use?
CREATE OR REPLACE VIEW v_q5_water_poverty AS
SELECT w.source_name, w.is_clean,
       COUNT(*) AS households,
       ROUND(100 * AVG(CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END), 1) AS poverty_pct
FROM household_service hs
JOIN household_poverty_clean hp ON hp.household_id = hs.household_id
JOIN water_source w ON w.water_source_id = hs.water_source_id
GROUP BY w.source_name, w.is_clean;

-- Option B interface: a report package. Every call checks the role first.
CREATE OR REPLACE PACKAGE pkg_report AS
  PROCEDURE q1_districts(p_user IN VARCHAR2);
  PROCEDURE q2_rural_urban(p_user IN VARCHAR2);
  PROCEDURE q3_education(p_user IN VARCHAR2);
  PROCEDURE q4_size(p_user IN VARCHAR2);
  PROCEDURE q5_water(p_user IN VARCHAR2);
END pkg_report;
/

CREATE OR REPLACE PACKAGE BODY pkg_report AS

  PROCEDURE q1_districts(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORT');
    DBMS_OUTPUT.PUT_LINE('Q1. Ten districts with the highest poverty rate (unweighted)');
    DBMS_OUTPUT.PUT_LINE(RPAD('District', 16) || RPAD('Province', 14) || LPAD('Households', 11) || LPAD('Poverty %', 11));
    FOR r IN (SELECT * FROM v_q1_poverty_by_district ORDER BY poverty_pct DESC FETCH FIRST 10 ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name, 16) || RPAD(r.province_name, 14)
                           || LPAD(r.households, 11) || LPAD(r.poverty_pct, 11));
    END LOOP;
  END q1_districts;

  PROCEDURE q2_rural_urban(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORT');
    DBMS_OUTPUT.PUT_LINE('Q2. Clean water and grid electricity, urban vs rural');
    DBMS_OUTPUT.PUT_LINE(RPAD('Area', 10) || LPAD('Households', 11) || LPAD('Clean water %', 15) || LPAD('Grid electricity %', 20));
    FOR r IN (SELECT * FROM v_q2_services_by_area ORDER BY area_name) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.area_name, 10) || LPAD(r.households, 11)
                           || LPAD(r.clean_water_pct, 15) || LPAD(r.grid_electricity_pct, 20));
    END LOOP;
  END q2_rural_urban;

  PROCEDURE q3_education(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORT');
    DBMS_OUTPUT.PUT_LINE('Q3. Poverty by education level of the household head');
    DBMS_OUTPUT.PUT_LINE(RPAD('Education level', 34) || LPAD('Households', 11) || LPAD('Poverty %', 11));
    FOR r IN (SELECT * FROM v_q3_education_head_poverty ORDER BY education_level_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.education_name, 34) || LPAD(r.households, 11) || LPAD(r.poverty_pct, 11));
    END LOOP;
  END q3_education;

  PROCEDURE q4_size(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORT');
    DBMS_OUTPUT.PUT_LINE('Q4. Poverty by household size');
    DBMS_OUTPUT.PUT_LINE(LPAD('Size', 6) || LPAD('Households', 12) || LPAD('Poverty %', 11));
    FOR r IN (SELECT * FROM v_q4_size_poverty ORDER BY hh_size) LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(r.hh_size, 6) || LPAD(r.households, 12) || LPAD(r.poverty_pct, 11));
    END LOOP;
  END q4_size;

  PROCEDURE q5_water(p_user IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_REPORT');
    DBMS_OUTPUT.PUT_LINE('Q5. Poverty by main drinking water source');
    DBMS_OUTPUT.PUT_LINE(RPAD('Water source', 34) || LPAD('Clean', 7) || LPAD('Households', 11) || LPAD('Poverty %', 11));
    FOR r IN (SELECT * FROM v_q5_water_poverty ORDER BY households DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.source_name, 34) || LPAD(r.is_clean, 7)
                           || LPAD(r.households, 11) || LPAD(r.poverty_pct, 11));
    END LOOP;
  END q5_water;

END pkg_report;
/
SHOW ERRORS