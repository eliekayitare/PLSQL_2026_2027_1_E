-- Preserve the second Fwd Header Length from the original CSV.
-- This allows us to validate the duplicate during ETL.

ALTER TABLE STAGING_TRAFFIC
ADD (
    fwd_header_length_duplicate_raw VARCHAR2(100)
);

-- Verify both columns exist.
SELECT
    column_name,
    data_type,
    data_length
FROM user_tab_columns
WHERE table_name = 'STAGING_TRAFFIC'
  AND column_name IN (
      'FWD_HEADER_LENGTH',
      'FWD_HEADER_LENGTH_DUPLICATE_RAW'
  )
ORDER BY column_name;