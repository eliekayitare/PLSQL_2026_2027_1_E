-- ============================================================
-- Project: Global Commodity Price Prediction and Early Warning System
-- File: 49_update_2023_load_run_count.sql
-- Author: MANZI KEVIN
-- Purpose: Record the number of imported 2023 staging rows
-- ============================================================

UPDATE DATA_LOAD_RUNS
SET
    TOTAL_ROWS = (
        SELECT COUNT(*)
        FROM STG_PRICE_OBSERVATIONS
        WHERE LOAD_RUN_ID = 1
    ),
    ACCEPTED_ROWS = 0,
    REJECTED_ROWS = 0
WHERE LOAD_RUN_ID = 1
  AND SOURCE_YEAR = 2023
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
WHERE LOAD_RUN_ID = 1;