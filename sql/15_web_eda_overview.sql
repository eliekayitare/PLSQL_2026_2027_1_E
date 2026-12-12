WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

CREATE OR REPLACE VIEW vw_web_eda_overview AS
SELECT
  (SELECT COUNT(*) FROM stg_raw_land_data) staging_rows,
  (SELECT COUNT(DISTINCT parcel_id) FROM stg_raw_land_data) unique_parcel_ids,
  (SELECT NVL(SUM(parcel_rows - 1),0)
   FROM (
     SELECT COUNT(*) parcel_rows
     FROM stg_raw_land_data
     WHERE parcel_id IS NOT NULL
     GROUP BY parcel_id
     HAVING COUNT(*) > 1
   )) duplicate_extra_rows,
  (SELECT COUNT(*)
   FROM stg_raw_land_data
   WHERE province IS NULL
      OR district IS NULL
      OR sector IS NULL
      OR land_right_type IS NULL
      OR current_status IS NULL) incomplete_core_rows,
  (SELECT COUNT(*) FROM stg_raw_land_data
   WHERE validation_status='CLEAN') clean_rows,
  (SELECT COUNT(*) FROM etl_reject_log) rejected_rows,
  (SELECT COUNT(*) FROM land_parcels) loaded_parcels
FROM dual;
