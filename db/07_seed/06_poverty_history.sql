-- Published district poverty rates (% of population below the poverty line), 5 series x 30
-- districts (decision D17). Two poverty lines, never mixed:
--   OLD_2014: EICV3, EICV4, EICV5 -> the BACKTEST (predict EICV5 from EICV3 and EICV4)
--   NEW_2024: EICV5 re-modelled by NISR, EICV7 -> the FORECAST for 2027
-- EICV5 on the old line is only published as a chart (EICV5 Poverty Profile, Figure 8). Its bars
-- are vector rectangles in the PDF: their heights were read and converted with the scale that
-- turns the EICV4 bars of the same chart back into EICV4 Table 8 (mean error 0.15, max 0.5 pt).
-- mid_year = the year in which most of the survey's fieldwork fell.

INSERT INTO poverty_history (location_id, eicv_round, survey_period, mid_year, poverty_rate, source, poverty_line)
SELECT l.location_id, 3, '2010/11', 2011, d.rate,
       'NISR EICV4 Poverty Profile, Table C3 (EICV3 2010/11 by district)', 'OLD_2014'
  FROM (
        SELECT 'Bugesera' name, 48.4 rate FROM dual UNION ALL
        SELECT 'Burera', 45.2 FROM dual UNION ALL
        SELECT 'Gakenke', 56.6 FROM dual UNION ALL
        SELECT 'Gasabo', 26.0 FROM dual UNION ALL
        SELECT 'Gatsibo', 43.1 FROM dual UNION ALL
        SELECT 'Gicumbi', 49.3 FROM dual UNION ALL
        SELECT 'Gisagara', 59.4 FROM dual UNION ALL
        SELECT 'Huye', 46.6 FROM dual UNION ALL
        SELECT 'Kamonyi', 46.7 FROM dual UNION ALL
        SELECT 'Karongi', 61.7 FROM dual UNION ALL
        SELECT 'Kayonza', 42.6 FROM dual UNION ALL
        SELECT 'Kicukiro', 8.3 FROM dual UNION ALL
        SELECT 'Kirehe', 47.9 FROM dual UNION ALL
        SELECT 'Muhanga', 53.6 FROM dual UNION ALL
        SELECT 'Musanze', 20.1 FROM dual UNION ALL
        SELECT 'Ngoma', 47.6 FROM dual UNION ALL
        SELECT 'Ngororero', 51.9 FROM dual UNION ALL
        SELECT 'Nyabihu', 28.6 FROM dual UNION ALL
        SELECT 'Nyagatare', 37.8 FROM dual UNION ALL
        SELECT 'Nyamagabe', 73.3 FROM dual UNION ALL
        SELECT 'Nyamasheke', 63.4 FROM dual UNION ALL
        SELECT 'Nyanza', 49.8 FROM dual UNION ALL
        SELECT 'Nyarugenge', 10.1 FROM dual UNION ALL
        SELECT 'Nyaruguru', 61.6 FROM dual UNION ALL
        SELECT 'Rubavu', 35.8 FROM dual UNION ALL
        SELECT 'Ruhango', 60.4 FROM dual UNION ALL
        SELECT 'Rulindo', 42.9 FROM dual UNION ALL
        SELECT 'Rusizi', 45.0 FROM dual UNION ALL
        SELECT 'Rutsiro', 53.0 FROM dual UNION ALL
        SELECT 'Rwamagana', 30.4 FROM dual
       ) d
  JOIN location l ON l.name = d.name AND l.location_type = 'DISTRICT';

INSERT INTO poverty_history (location_id, eicv_round, survey_period, mid_year, poverty_rate, source, poverty_line)
SELECT l.location_id, 4, '2013/14', 2014, d.rate,
       'NISR EICV4 Poverty Profile, Table 8', 'OLD_2014'
  FROM (
        SELECT 'Bugesera' name, 34.3 rate FROM dual UNION ALL
        SELECT 'Burera', 50.4 FROM dual UNION ALL
        SELECT 'Gakenke', 42.0 FROM dual UNION ALL
        SELECT 'Gasabo', 23.4 FROM dual UNION ALL
        SELECT 'Gatsibo', 43.8 FROM dual UNION ALL
        SELECT 'Gicumbi', 55.3 FROM dual UNION ALL
        SELECT 'Gisagara', 53.3 FROM dual UNION ALL
        SELECT 'Huye', 32.5 FROM dual UNION ALL
        SELECT 'Kamonyi', 25.9 FROM dual UNION ALL
        SELECT 'Karongi', 45.3 FROM dual UNION ALL
        SELECT 'Kayonza', 26.4 FROM dual UNION ALL
        SELECT 'Kicukiro', 16.3 FROM dual UNION ALL
        SELECT 'Kirehe', 41.8 FROM dual UNION ALL
        SELECT 'Muhanga', 30.5 FROM dual UNION ALL
        SELECT 'Musanze', 34.9 FROM dual UNION ALL
        SELECT 'Ngoma', 46.8 FROM dual UNION ALL
        SELECT 'Ngororero', 49.6 FROM dual UNION ALL
        SELECT 'Nyabihu', 39.6 FROM dual UNION ALL
        SELECT 'Nyagatare', 44.1 FROM dual UNION ALL
        SELECT 'Nyamagabe', 41.5 FROM dual UNION ALL
        SELECT 'Nyamasheke', 62.0 FROM dual UNION ALL
        SELECT 'Nyanza', 38.0 FROM dual UNION ALL
        SELECT 'Nyarugenge', 19.9 FROM dual UNION ALL
        SELECT 'Nyaruguru', 47.9 FROM dual UNION ALL
        SELECT 'Rubavu', 35.5 FROM dual UNION ALL
        SELECT 'Ruhango', 37.8 FROM dual UNION ALL
        SELECT 'Rulindo', 48.1 FROM dual UNION ALL
        SELECT 'Rusizi', 35.1 FROM dual UNION ALL
        SELECT 'Rutsiro', 51.4 FROM dual UNION ALL
        SELECT 'Rwamagana', 25.4 FROM dual
       ) d
  JOIN location l ON l.name = d.name AND l.location_type = 'DISTRICT';

INSERT INTO poverty_history (location_id, eicv_round, survey_period, mid_year, poverty_rate, source, poverty_line)
SELECT l.location_id, 5, '2016/17', 2017, d.rate,
       'NISR EICV5 Poverty Profile, Figure 8 bars read from the PDF, calibrated on EICV4 Table 8 (+/-0.5 pt)', 'OLD_2014'
  FROM (
        SELECT 'Bugesera' name, 40.3 rate FROM dual UNION ALL
        SELECT 'Burera', 49.8 FROM dual UNION ALL
        SELECT 'Gakenke', 34.2 FROM dual UNION ALL
        SELECT 'Gasabo', 15.8 FROM dual UNION ALL
        SELECT 'Gatsibo', 42.1 FROM dual UNION ALL
        SELECT 'Gicumbi', 34.7 FROM dual UNION ALL
        SELECT 'Gisagara', 55.6 FROM dual UNION ALL
        SELECT 'Huye', 40.2 FROM dual UNION ALL
        SELECT 'Kamonyi', 22.3 FROM dual UNION ALL
        SELECT 'Karongi', 52.7 FROM dual UNION ALL
        SELECT 'Kayonza', 26.7 FROM dual UNION ALL
        SELECT 'Kicukiro', 11.4 FROM dual UNION ALL
        SELECT 'Kirehe', 44.6 FROM dual UNION ALL
        SELECT 'Muhanga', 32.6 FROM dual UNION ALL
        SELECT 'Musanze', 40.7 FROM dual UNION ALL
        SELECT 'Ngoma', 37.8 FROM dual UNION ALL
        SELECT 'Ngororero', 47.7 FROM dual UNION ALL
        SELECT 'Nyabihu', 46.8 FROM dual UNION ALL
        SELECT 'Nyagatare', 44.8 FROM dual UNION ALL
        SELECT 'Nyamagabe', 48.6 FROM dual UNION ALL
        SELECT 'Nyamasheke', 69.3 FROM dual UNION ALL
        SELECT 'Nyanza', 46.5 FROM dual UNION ALL
        SELECT 'Nyarugenge', 11.8 FROM dual UNION ALL
        SELECT 'Nyaruguru', 52.4 FROM dual UNION ALL
        SELECT 'Rubavu', 35.7 FROM dual UNION ALL
        SELECT 'Ruhango', 38.0 FROM dual UNION ALL
        SELECT 'Rulindo', 54.2 FROM dual UNION ALL
        SELECT 'Rusizi', 33.5 FROM dual UNION ALL
        SELECT 'Rutsiro', 49.5 FROM dual UNION ALL
        SELECT 'Rwamagana', 18.9 FROM dual
       ) d
  JOIN location l ON l.name = d.name AND l.location_type = 'DISTRICT';

INSERT INTO poverty_history (location_id, eicv_round, survey_period, mid_year, poverty_rate, source, poverty_line)
SELECT l.location_id, 5, '2016/17', 2017, d.rate,
       'NISR EICV7 Poverty Profile, Annex B (2017 modelled on the new poverty line)', 'NEW_2024'
  FROM (
        SELECT 'Bugesera' name, 40.8 rate FROM dual UNION ALL
        SELECT 'Burera', 25.5 FROM dual UNION ALL
        SELECT 'Gakenke', 36.7 FROM dual UNION ALL
        SELECT 'Gasabo', 18.1 FROM dual UNION ALL
        SELECT 'Gatsibo', 38.0 FROM dual UNION ALL
        SELECT 'Gicumbi', 24.6 FROM dual UNION ALL
        SELECT 'Gisagara', 59.5 FROM dual UNION ALL
        SELECT 'Huye', 39.4 FROM dual UNION ALL
        SELECT 'Kamonyi', 53.0 FROM dual UNION ALL
        SELECT 'Karongi', 53.0 FROM dual UNION ALL
        SELECT 'Kayonza', 51.0 FROM dual UNION ALL
        SELECT 'Kicukiro', 8.2 FROM dual UNION ALL
        SELECT 'Kirehe', 26.0 FROM dual UNION ALL
        SELECT 'Muhanga', 33.2 FROM dual UNION ALL
        SELECT 'Musanze', 42.3 FROM dual UNION ALL
        SELECT 'Ngoma', 34.0 FROM dual UNION ALL
        SELECT 'Ngororero', 44.4 FROM dual UNION ALL
        SELECT 'Nyabihu', 39.6 FROM dual UNION ALL
        SELECT 'Nyagatare', 48.6 FROM dual UNION ALL
        SELECT 'Nyamagabe', 67.6 FROM dual UNION ALL
        SELECT 'Nyamasheke', 53.6 FROM dual UNION ALL
        SELECT 'Nyanza', 46.9 FROM dual UNION ALL
        SELECT 'Nyarugenge', 11.6 FROM dual UNION ALL
        SELECT 'Nyaruguru', 52.6 FROM dual UNION ALL
        SELECT 'Rubavu', 49.2 FROM dual UNION ALL
        SELECT 'Ruhango', 26.2 FROM dual UNION ALL
        SELECT 'Rulindo', 35.2 FROM dual UNION ALL
        SELECT 'Rusizi', 59.0 FROM dual UNION ALL
        SELECT 'Rutsiro', 59.9 FROM dual UNION ALL
        SELECT 'Rwamagana', 29.6 FROM dual
       ) d
  JOIN location l ON l.name = d.name AND l.location_type = 'DISTRICT';

INSERT INTO poverty_history (location_id, eicv_round, survey_period, mid_year, poverty_rate, source, poverty_line)
SELECT l.location_id, 7, '2023/24', 2024, d.rate,
       'NISR EICV7 Poverty Profile, Annex B (2024 actual)', 'NEW_2024'
  FROM (
        SELECT 'Bugesera' name, 23.7 rate FROM dual UNION ALL
        SELECT 'Burera', 22.0 FROM dual UNION ALL
        SELECT 'Gakenke', 24.5 FROM dual UNION ALL
        SELECT 'Gasabo', 11.1 FROM dual UNION ALL
        SELECT 'Gatsibo', 18.4 FROM dual UNION ALL
        SELECT 'Gicumbi', 13.3 FROM dual UNION ALL
        SELECT 'Gisagara', 45.6 FROM dual UNION ALL
        SELECT 'Huye', 24.2 FROM dual UNION ALL
        SELECT 'Kamonyi', 39.7 FROM dual UNION ALL
        SELECT 'Karongi', 38.2 FROM dual UNION ALL
        SELECT 'Kayonza', 36.6 FROM dual UNION ALL
        SELECT 'Kicukiro', 6.9 FROM dual UNION ALL
        SELECT 'Kirehe', 14.2 FROM dual UNION ALL
        SELECT 'Muhanga', 15.0 FROM dual UNION ALL
        SELECT 'Musanze', 21.0 FROM dual UNION ALL
        SELECT 'Ngoma', 30.9 FROM dual UNION ALL
        SELECT 'Ngororero', 30.2 FROM dual UNION ALL
        SELECT 'Nyabihu', 20.2 FROM dual UNION ALL
        SELECT 'Nyagatare', 36.4 FROM dual UNION ALL
        SELECT 'Nyamagabe', 51.4 FROM dual UNION ALL
        SELECT 'Nyamasheke', 42.8 FROM dual UNION ALL
        SELECT 'Nyanza', 43.3 FROM dual UNION ALL
        SELECT 'Nyarugenge', 6.8 FROM dual UNION ALL
        SELECT 'Nyaruguru', 39.7 FROM dual UNION ALL
        SELECT 'Rubavu', 38.8 FROM dual UNION ALL
        SELECT 'Ruhango', 15.0 FROM dual UNION ALL
        SELECT 'Rulindo', 21.6 FROM dual UNION ALL
        SELECT 'Rusizi', 44.2 FROM dual UNION ALL
        SELECT 'Rutsiro', 40.8 FROM dual UNION ALL
        SELECT 'Rwamagana', 23.8 FROM dual
       ) d
  JOIN location l ON l.name = d.name AND l.location_type = 'DISTRICT';

COMMIT;
