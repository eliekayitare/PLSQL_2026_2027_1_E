-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 50_update_2024_load_run_count.sql
-- Author: MANZI KEVIN
-- Purpose: Record the number of imported 2024 staging rows
-- ============================================================

UPDATE DATA_LOAD_RUNS
SET
    TOTAL_ROWS = (
        SELECT COUNT(*)
        FROM STG_PRICE_OBSERVATIONS
        WHERE LOAD_RUN_ID = 2
    ),
    ACCEPTED_ROWS = 0,
    REJECTED_ROWS = 0
WHERE LOAD_RUN_ID = 2
  AND SOURCE_YEAR = 2024
  AND STATUS = 'STARTED';

COMMIT;

-- Verify the updated load run.
SELECT
    LOAD_RUN_ID,
    SOURCE_FILE,
    SOURCE_YEAR,
    STATUS,
    TOTAL_ROWS,
    ACCEPTED_ROWS,
    REJECTED_ROWS,
    LOAD_COMPLETED_AT
FROM DATA_LOAD_RUNS
WHERE LOAD_RUN_ID = 2;