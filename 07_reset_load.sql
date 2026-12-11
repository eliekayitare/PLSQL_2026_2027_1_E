-- Reset the clean/reject tables for a load_id while preserving eq_raw (run as EQ_APP)
DELETE FROM earthquakes WHERE load_id = 1;
DELETE FROM eq_rejects  WHERE load_id = 1;

UPDATE load_runs
SET    status = 'EXTRACTED', rows_loaded = 0, rows_rejected = 0, finished_at = NULL
WHERE  load_id = 1;

COMMIT;
