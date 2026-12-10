-- =============================================================
-- Clean Water Access Tracker
-- File   : 09_views.sql
-- Purpose: One view for each question in the proposal.
--          The charts (notebook) and the AI read ONLY these views.
--   Q1 v_ai_district_water   : which district has the most homes without clean water
--   Q2 v_ai_rural_urban      : average time to get water, rural vs urban
--   Q3 v_ai_water_treatment  : how many homes treat their water
--   Q4 v_ai_water_and_toilet : districts that lack both clean water and a toilet
--   Q5 v_ai_flagged_projects : flagged districts and their water projects
--   +  v_ai_water_sources    : where homes get their water (national)
--   +  v_ai_projects         : all water projects and their progress
-- Percentages use the DHS sample weight so they represent all of Rwanda.
-- =============================================================

CREATE OR REPLACE VIEW v_ai_district_water AS
SELECT d.district_name,
       p.province_name,
       d.total_households   AS homes_surveyed,
       d.unsafe_water_pct,
       d.no_toilet_pct,
       d.is_flagged
FROM districts d
JOIN provinces p ON p.province_id = d.province_id;

CREATE OR REPLACE VIEW v_ai_rural_urban AS
SELECT CASE h.area_type WHEN 'U' THEN 'Urban' ELSE 'Rural' END AS area,
       COUNT(*) AS homes_surveyed,
       ROUND(SUM(h.minutes_to_water * h.sample_weight)
             / SUM(CASE WHEN h.minutes_to_water IS NOT NULL THEN h.sample_weight END), 1)
             AS avg_minutes_to_water,
       ROUND(100 * SUM(CASE WHEN h.water_on_premises = 'Y' THEN h.sample_weight ELSE 0 END)
             / SUM(h.sample_weight), 1) AS pct_water_at_home,
       ROUND(100 * SUM(CASE WHEN w.safety_class = 'UNSAFE' THEN h.sample_weight ELSE 0 END)
             / SUM(h.sample_weight), 1) AS unsafe_water_pct
FROM households h
JOIN water_sources w ON w.source_code = h.source_code
GROUP BY h.area_type;

CREATE OR REPLACE VIEW v_ai_water_treatment AS
SELECT d.district_name,
       COUNT(*) AS homes_surveyed,
       SUM(CASE WHEN h.treats_water = 'Y' THEN 1 ELSE 0 END) AS homes_that_treat,
       ROUND(100 * SUM(CASE WHEN h.treats_water = 'Y' THEN h.sample_weight ELSE 0 END)
             / SUM(h.sample_weight), 1) AS pct_that_treat
FROM households h
JOIN districts d ON d.district_id = h.district_id
GROUP BY d.district_name;

CREATE OR REPLACE VIEW v_ai_water_and_toilet AS
SELECT district_name,
       unsafe_water_pct,
       no_toilet_pct,
       CASE
         WHEN unsafe_water_pct > 30 AND no_toilet_pct > 30 THEN 'LACKS BOTH'
         WHEN unsafe_water_pct > 30 THEN 'LACKS SAFE WATER'
         WHEN no_toilet_pct > 30 THEN 'LACKS GOOD TOILETS'
         ELSE 'OK'
       END AS situation
FROM districts;

CREATE OR REPLACE VIEW v_ai_flagged_projects AS
SELECT d.district_name,
       d.unsafe_water_pct,
       d.flagged_on,
       COUNT(p.project_id) AS total_projects,
       SUM(CASE WHEN p.status <> 'CLOSED' THEN 1 ELSE 0 END) AS open_projects,
       CASE WHEN COUNT(p.project_id) = 0 THEN 'NO PROJECT YET' ELSE 'HAS PROJECT' END AS project_status
FROM districts d
LEFT JOIN water_projects p ON p.district_id = d.district_id
WHERE d.is_flagged = 'Y'
GROUP BY d.district_name, d.unsafe_water_pct, d.flagged_on;

CREATE OR REPLACE VIEW v_ai_water_sources AS
SELECT w.source_name,
       w.safety_class,
       COUNT(*) AS homes_surveyed,
       ROUND(100 * SUM(h.sample_weight) / (SELECT SUM(sample_weight) FROM households), 1) AS pct_of_homes
FROM households h
JOIN water_sources w ON w.source_code = h.source_code
GROUP BY w.source_name, w.safety_class;

CREATE OR REPLACE VIEW v_ai_projects AS
SELECT p.project_id,
       p.title,
       d.district_name,
       w.source_name AS planned_source,
       p.families_to_serve,
       p.families_served,
       p.status,
       p.start_date,
       p.end_date
FROM water_projects p
JOIN districts d     ON d.district_id = p.district_id
JOIN water_sources w ON w.source_code = p.planned_source;