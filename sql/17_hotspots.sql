-- =====================================================================
-- 17_hotspots.sql  (run as RSAMS)                       INNOVATION
-- ACCIDENT HOTSPOT FINDER
-- Splits Great Britain into a grid of squares (default 1 km x 1 km),
-- counts the collisions in each square and ranks the squares, so road
-- safety teams can see the exact spots to fix (a junction, a stretch of
-- the A4) instead of whole cities.
--
-- Uses: object types, a nested table type, a PIPELINED table function
-- (rows are streamed to SQL one by one with PIPE ROW), a parameterised
-- explicit cursor, STATS_MODE, and the role check from PKG_SECURITY.
--
--   SELECT * FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10));
-- =====================================================================

-- ---------- types ------------------------------------------------------
CREATE OR REPLACE TYPE t_hotspot FORCE AS OBJECT (
  rank_no          NUMBER,
  cell_id          VARCHAR2(40),     -- "lat_index:lon_index" of the grid square
  centre_lat       NUMBER,           -- average position of its collisions
  centre_lon       NUMBER,
  local_authority  VARCHAR2(100),    -- most common area in the square
  police_force     VARCHAR2(100),
  main_road        VARCHAR2(40),     -- most common road, e.g. A4, M6, B6280
  collisions       NUMBER,
  fatal            NUMBER,
  serious          NUMBER,
  slight           NUMBER,
  casualties       NUMBER,
  risk_score       NUMBER,           -- fatal*10 + serious*3 + slight
  ksi_pct          NUMBER,           -- % of collisions killed or seriously injured
  dark_pct         NUMBER            -- % of collisions in darkness
);
/
CREATE OR REPLACE TYPE t_hotspot_tab FORCE AS TABLE OF t_hotspot;
/

-- ---------- package ----------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_hotspots AS
  c_km_per_degree CONSTANT NUMBER := 111.32;

  -- p_rank_by: 'HARM'     = total harm (risk score)            -> where most damage happens
  --            'SEVERITY' = share of killed/seriously injured   -> where crashes are worst
  -- p_min_collisions: ignore squares with fewer collisions (avoids 1-crash "hotspots")
  FUNCTION find_hotspots (p_cell_km        IN NUMBER   DEFAULT 1,
                          p_rank_by        IN VARCHAR2 DEFAULT 'HARM',
                          p_min_collisions IN NUMBER   DEFAULT 10,
                          p_police_force   IN NUMBER   DEFAULT NULL,
                          p_top            IN NUMBER   DEFAULT 50)
    RETURN t_hotspot_tab PIPELINED;

  -- same, for the website: checks the role first, returns a ref cursor
  FUNCTION get_hotspots (p_cell_km        IN NUMBER   DEFAULT 1,
                         p_rank_by        IN VARCHAR2 DEFAULT 'HARM',
                         p_min_collisions IN NUMBER   DEFAULT 10,
                         p_police_force   IN NUMBER   DEFAULT NULL,
                         p_top            IN NUMBER   DEFAULT 50) RETURN SYS_REFCURSOR;

  -- the individual collisions inside one square (drill-down)
  FUNCTION hotspot_collisions (p_cell_id IN VARCHAR2, p_cell_km IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR;

  -- how concentrated crashes are: how many squares hold p_share % of all collisions
  FUNCTION squares_for_share (p_share_pct IN NUMBER DEFAULT 25, p_cell_km IN NUMBER DEFAULT 1) RETURN VARCHAR2;

  PROCEDURE print_hotspots (p_top IN NUMBER DEFAULT 10, p_rank_by IN VARCHAR2 DEFAULT 'HARM');
END pkg_hotspots;
/

CREATE OR REPLACE PACKAGE BODY pkg_hotspots AS

  -- size of one grid square in degrees of latitude
  FUNCTION lat_step (p_cell_km NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN p_cell_km / c_km_per_degree;
  END lat_step;

  PROCEDURE check_args (p_cell_km NUMBER, p_rank_by VARCHAR2) IS
  BEGIN
    IF p_cell_km IS NULL OR p_cell_km NOT BETWEEN 0.25 AND 10 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Square size must be between 0.25 and 10 km.');
    END IF;
    IF UPPER(p_rank_by) NOT IN ('HARM', 'SEVERITY') THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Rank by must be HARM or SEVERITY.');
    END IF;
  END check_args;

  -- ------------------------------------------------------------------
  FUNCTION find_hotspots (p_cell_km        IN NUMBER   DEFAULT 1,
                          p_rank_by        IN VARCHAR2 DEFAULT 'HARM',
                          p_min_collisions IN NUMBER   DEFAULT 10,
                          p_police_force   IN NUMBER   DEFAULT NULL,
                          p_top            IN NUMBER   DEFAULT 50)
    RETURN t_hotspot_tab PIPELINED
  IS
    -- every collision is put in a square: row index from latitude, column
    -- index from longitude (a degree of longitude gets shorter further north,
    -- so the column width uses the cosine of the square's latitude)
    CURSOR c_squares (cp_step NUMBER, cp_min NUMBER, cp_force NUMBER, cp_rank VARCHAR2) IS
      WITH cells AS (
        SELECT c.*,
               FLOOR(c.latitude / cp_step) AS lat_idx,
               FLOOR(c.longitude / (cp_step / COS((FLOOR(c.latitude / cp_step) + 0.5) * cp_step * ACOS(-1) / 180))) AS lon_idx,
               CASE
                 WHEN c.first_road_class IS NULL THEN NULL
                 WHEN c.first_road_class IN (1,2,3,4,5) AND c.first_road_number > 0 THEN
                      DECODE(c.first_road_class, 1,'M', 2,'A', 3,'A', 4,'B', 5,'C') || c.first_road_number ||
                      DECODE(c.first_road_class, 2, '(M)', '')
                 ELSE 'Unclassified road'
               END AS road_label
          FROM collisions c
         WHERE cp_force IS NULL OR c.police_force_code = cp_force)
      SELECT x.lat_idx || ':' || x.lon_idx                      AS cell_id,
             ROUND(AVG(x.latitude), 5)                           AS centre_lat,
             ROUND(AVG(x.longitude), 5)                          AS centre_lon,
             STATS_MODE(la.la_name)                              AS local_authority,
             STATS_MODE(f.force_name)                            AS police_force,
             STATS_MODE(x.road_label)                            AS main_road,
             COUNT(*)                                            AS collisions,
             SUM(CASE WHEN x.severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
             SUM(CASE WHEN x.severity_code = 2 THEN 1 ELSE 0 END) AS serious,
             SUM(CASE WHEN x.severity_code = 3 THEN 1 ELSE 0 END) AS slight,
             SUM(x.number_of_casualties)                         AS casualties,
             ROUND(100 * AVG(CASE WHEN x.is_dark = 'Y' THEN 1 ELSE 0 END), 1) AS dark_pct
        FROM cells x
        JOIN police_forces f          ON f.police_force_code = x.police_force_code
        LEFT JOIN local_authorities la ON la.la_code = x.la_code
       GROUP BY x.lat_idx, x.lon_idx
      HAVING COUNT(*) >= cp_min
       ORDER BY CASE WHEN cp_rank = 'SEVERITY'
                     THEN SUM(CASE WHEN x.severity_code <= 2 THEN 1 ELSE 0 END) / COUNT(*)
                     ELSE pkg_analyst.risk_score(SUM(CASE WHEN x.severity_code = 1 THEN 1 ELSE 0 END),
                                                 SUM(CASE WHEN x.severity_code = 2 THEN 1 ELSE 0 END),
                                                 SUM(CASE WHEN x.severity_code = 3 THEN 1 ELSE 0 END))
                END DESC,
                COUNT(*) DESC;
    l_rank NUMBER := 0;
  BEGIN
    check_args(p_cell_km, p_rank_by);
    FOR r IN c_squares(lat_step(p_cell_km), NVL(p_min_collisions, 1), p_police_force, UPPER(p_rank_by)) LOOP
      l_rank := l_rank + 1;
      PIPE ROW (t_hotspot(
        l_rank, r.cell_id, r.centre_lat, r.centre_lon, r.local_authority, r.police_force, r.main_road,
        r.collisions, r.fatal, r.serious, r.slight, r.casualties,
        pkg_analyst.risk_score(r.fatal, r.serious, r.slight),
        ROUND(100 * (r.fatal + r.serious) / r.collisions, 1),
        r.dark_pct));
      EXIT WHEN l_rank >= NVL(p_top, 50);
    END LOOP;
    RETURN;
  END find_hotspots;

  -- ------------------------------------------------------------------
  FUNCTION get_hotspots (p_cell_km        IN NUMBER   DEFAULT 1,
                         p_rank_by        IN VARCHAR2 DEFAULT 'HARM',
                         p_min_collisions IN NUMBER   DEFAULT 10,
                         p_police_force   IN NUMBER   DEFAULT NULL,
                         p_top            IN NUMBER   DEFAULT 50) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    check_args(p_cell_km, p_rank_by);
    OPEN l_rc FOR
      SELECT * FROM TABLE(pkg_hotspots.find_hotspots(p_cell_km, p_rank_by, p_min_collisions, p_police_force, p_top));
    RETURN l_rc;
  END get_hotspots;

  -- ------------------------------------------------------------------
  FUNCTION hotspot_collisions (p_cell_id IN VARCHAR2, p_cell_km IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR IS
    l_rc      SYS_REFCURSOR;
    l_step    NUMBER := lat_step(p_cell_km);
    l_lat_idx NUMBER;
    l_lon_idx NUMBER;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    check_args(p_cell_km, 'HARM');
    IF p_cell_id IS NULL OR NOT REGEXP_LIKE(p_cell_id, '^-?[0-9]+:-?[0-9]+$') THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Square id must look like 5734:-10.');
    END IF;
    l_lat_idx := TO_NUMBER(SUBSTR(p_cell_id, 1, INSTR(p_cell_id, ':') - 1));
    l_lon_idx := TO_NUMBER(SUBSTR(p_cell_id, INSTR(p_cell_id, ':') + 1));
    OPEN l_rc FOR
      SELECT v.collision_index, v.collision_date, c.collision_time, v.collision_severity, v.road_type,
             v.speed_limit, v.light_condition, v.weather, v.road_surface, v.junction_detail,
             v.number_of_vehicles, v.number_of_casualties
        FROM v_collision_facts v
        JOIN collisions c ON c.collision_index = v.collision_index
       WHERE FLOOR(c.latitude / l_step) = l_lat_idx
         AND FLOOR(c.longitude / (l_step / COS((l_lat_idx + 0.5) * l_step * ACOS(-1) / 180))) = l_lon_idx
       ORDER BY v.severity_code, v.collision_date DESC;
    RETURN l_rc;
  END hotspot_collisions;

  -- ------------------------------------------------------------------
  FUNCTION squares_for_share (p_share_pct IN NUMBER DEFAULT 25, p_cell_km IN NUMBER DEFAULT 1) RETURN VARCHAR2 IS
    l_step    NUMBER := lat_step(p_cell_km);   -- private function: called here, not inside the SQL
    l_need    NUMBER;
    l_squares NUMBER;
    l_total   NUMBER;
  BEGIN
    check_args(p_cell_km, 'HARM');
    -- squares sorted from busiest down; count how many are needed to reach the share
    WITH cells AS (
      SELECT FLOOR(latitude / l_step) || ':' ||
             FLOOR(longitude / (l_step / COS((FLOOR(latitude / l_step) + 0.5) * l_step * ACOS(-1) / 180))) AS cell
        FROM collisions),
    counts AS (SELECT cell, COUNT(*) AS n FROM cells GROUP BY cell),
    running AS (SELECT n, SUM(n) OVER (ORDER BY n DESC, cell ROWS UNBOUNDED PRECEDING) AS run_total,
                       SUM(n) OVER () AS total, COUNT(*) OVER () AS squares
                  FROM counts)
    SELECT MIN(total), MIN(squares), COUNT(CASE WHEN run_total < total * p_share_pct / 100 THEN 1 END) + 1
      INTO l_total, l_squares, l_need
      FROM running;
    RETURN p_share_pct || '% of all ' || l_total || ' collisions happen in ' || l_need || ' of the ' || l_squares ||
           ' occupied ' || p_cell_km || ' km squares (' || ROUND(100 * l_need / l_squares, 1) || '%).';
  END squares_for_share;

  -- ------------------------------------------------------------------
  PROCEDURE print_hotspots (p_top IN NUMBER DEFAULT 10, p_rank_by IN VARCHAR2 DEFAULT 'HARM') IS
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    DBMS_OUTPUT.PUT_LINE('Top ' || p_top || ' accident hotspots (1 km squares, ranked by ' || UPPER(p_rank_by) || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('#', 4) || RPAD('Area', 22) || RPAD('Main road', 18) || LPAD('Coll', 6) ||
                         LPAD('Fatal', 6) || LPAD('Serious', 8) || LPAD('Risk', 6) || LPAD('KSI%', 7) || '  Map (lat, lon)');
    FOR h IN (SELECT * FROM TABLE(pkg_hotspots.find_hotspots(1, p_rank_by, 10, NULL, p_top))) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(h.rank_no, 4) || RPAD(SUBSTR(NVL(h.local_authority, '?'), 1, 21), 22) ||
                           RPAD(SUBSTR(NVL(h.main_road, '-'), 1, 17), 18) || LPAD(h.collisions, 6) ||
                           LPAD(h.fatal, 6) || LPAD(h.serious, 8) || LPAD(h.risk_score, 6) ||
                           LPAD(TO_CHAR(h.ksi_pct, 'FM990.0'), 7) || '  ' || h.centre_lat || ', ' || h.centre_lon);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(squares_for_share(25, 1));
  END print_hotspots;
END pkg_hotspots;
/

-- ---------- read-only view for the chatbot ------------------------------
CREATE OR REPLACE VIEW v_ai_hotspots AS
SELECT rank_no, local_authority, police_force, main_road, collisions, fatal, serious, slight,
       casualties, risk_score, ksi_pct, dark_pct, centre_lat, centre_lon
  FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10, NULL, 200))
WITH READ ONLY;

GRANT EXECUTE ON pkg_hotspots TO rsams_app;
GRANT SELECT ON v_ai_hotspots TO rsams_ai;

-- quick check
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT rank_no, local_authority, main_road, collisions, fatal, serious, risk_score, ksi_pct
  FROM TABLE(pkg_hotspots.find_hotspots(1, 'HARM', 10, NULL, 10));
SELECT pkg_hotspots.squares_for_share(25, 1) AS concentration FROM dual;
