-- =====================================================================
-- 17_ai_views_grants.sql  
--   1) one more view for the AI (sector totals)
--   2) a short description on every AI view and its columns: the AI reads these descriptions
--   3) GRANT SELECT on the v_ai_* views to ai_reader. Nothing else is granted, so it cannot change data.
-- =====================================================================

CREATE OR REPLACE VIEW v_ai_sectors AS
SELECT sector_name, district_name, readings, areas, avg_pm25, pct_above_who
  FROM v_q1_sector_pollution;

COMMENT ON TABLE v_ai_hourly IS 'Average PM2.5 of one map area in one hour (Kigali local time), with the air quality level. One row per area per hour.';
COMMENT ON COLUMN v_ai_hourly.area_id IS 'Number of the map tile (about 200 m square)';
COMMENT ON COLUMN v_ai_hourly.sector_name IS 'Sector (neighbourhood) of the tile, for example Kacyiru, Remera, Kimironko';
COMMENT ON COLUMN v_ai_hourly.district_name IS 'District of the tile, for example Gasabo, Kicukiro, Nyarugenge';
COMMENT ON COLUMN v_ai_hourly.hour_start IS 'Start of the hour, Kigali local time';
COMMENT ON COLUMN v_ai_hourly.report_date IS 'Date of the hour (a DATE)';
COMMENT ON COLUMN v_ai_hourly.local_hour IS 'Hour of the day, 0 to 23';
COMMENT ON COLUMN v_ai_hourly.weekday IS 'Day of the week: MON, TUE, WED, THU, FRI, SAT, SUN';
COMMENT ON COLUMN v_ai_hourly.avg_pm25 IS 'Average PM2.5 in micrograms per cubic metre for that area and hour';
COMMENT ON COLUMN v_ai_hourly.reading_count IS 'Number of sensor readings behind the average';
COMMENT ON COLUMN v_ai_hourly.confidence IS 'NORMAL = enough readings, LOW = few readings';
COMMENT ON COLUMN v_ai_hourly.category_name IS 'Air quality level name';
COMMENT ON COLUMN v_ai_hourly.alert_level IS '1 Good, 2 Moderate, 3 Unhealthy for Sensitive Groups, 4 Unhealthy, 5 Very Unhealthy, 6 Hazardous';

COMMENT ON TABLE v_ai_sectors IS 'Totals per sector over all the days: number of readings, average PM2.5, and the percentage of readings above the WHO guideline of 15. Use it for questions about a sector or district.';
COMMENT ON COLUMN v_ai_sectors.avg_pm25 IS 'Average PM2.5 of all readings in the sector, micrograms per cubic metre';
COMMENT ON COLUMN v_ai_sectors.pct_above_who IS 'Percent of readings above the WHO daily guideline of 15';

COMMENT ON TABLE v_ai_daily IS 'City-wide totals per day: number of readings, average and maximum PM2.5, and percent of readings above the WHO guideline of 15.';
COMMENT ON COLUMN v_ai_daily.report_date IS 'The day (a DATE), September 2021';

COMMENT ON TABLE v_ai_areas IS 'The map tiles with their sector, district and centre position.';

COMMENT ON TABLE v_ai_alerts IS 'Alerts raised when an area reached Unhealthy or worse. status is OPEN, ACKNOWLEDGED or CLOSED. source is MEASURED or PREDICTED.';

COMMENT ON TABLE v_ai_rejects IS 'Readings rejected by the data cleaning of the latest load, by reason, with the number and the percent of rows read.';

COMMENT ON TABLE v_ai_levels IS 'The air quality levels: alert_level 1 to 6, the PM2.5 value where each level starts (pm25_min), and the health advice for it.';

COMMENT ON TABLE v_ai_predictions IS 'Predicted PM2.5 for tomorrow (Tuesday 21 September 2021) by area and hour, with the air quality level and the method used.';
COMMENT ON COLUMN v_ai_predictions.predicted_pm25 IS 'Predicted PM2.5 in micrograms per cubic metre';
COMMENT ON COLUMN v_ai_predictions.target_hour IS 'The hour that is predicted, Kigali local time';

GRANT SELECT ON v_ai_hourly   TO ai_reader;
GRANT SELECT ON v_ai_sectors TO ai_reader;
GRANT SELECT ON v_ai_daily  TO ai_reader;
GRANT SELECT ON v_ai_areas  TO ai_reader;
GRANT SELECT ON v_ai_alerts  TO ai_reader;
GRANT SELECT ON v_ai_rejects  TO ai_reader;
GRANT SELECT ON v_ai_levels TO ai_reader;
GRANT SELECT ON v_ai_predictions TO ai_reader;

