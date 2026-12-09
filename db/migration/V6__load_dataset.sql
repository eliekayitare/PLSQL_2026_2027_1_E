-- ==========================================================
-- V6__load_dataset.sql
-- Procedure to load and validate the staging data
-- ==========================================================

CREATE OR REPLACE PROCEDURE sp_load_nsch_dataset(p_batch_id UUID)
AS $$
DECLARE
    v_total_rows INTEGER := 0;
    v_loaded_rows INTEGER := 0;
    v_rejected_rows INTEGER := 0;
    r RECORD;
BEGIN
    -- 1. Count total rows in staging
    SELECT COUNT(*) INTO v_total_rows FROM stg_nsch_2024 WHERE import_batch_id = p_batch_id;

    -- 2. Loop through staging rows and validate them
    FOR r IN SELECT * FROM stg_nsch_2024 WHERE import_batch_id = p_batch_id AND validation_status = 'PENDING' LOOP
        
        -- Validation Rule: Age must be a valid number (not blank or invalid)
        IF r.sc_age_years IS NULL OR r.sc_age_years = '' OR r.sc_age_years NOT SIMILAR TO '[0-9]+' THEN
            -- Reject the row
            INSERT INTO etl_rejected_row (import_batch_id, raw_row_id, rejection_reason)
            VALUES (p_batch_id, r.raw_row_id, 'Invalid or missing Age (sc_age_years)');
            
            UPDATE stg_nsch_2024 SET validation_status = 'REJECTED' WHERE raw_row_id = r.raw_row_id;
            v_rejected_rows := v_rejected_rows + 1;
        ELSE
            -- Accept the row
            UPDATE stg_nsch_2024 SET validation_status = 'VALID' WHERE raw_row_id = r.raw_row_id;
            v_loaded_rows := v_loaded_rows + 1;
        END IF;
    END LOOP;

    -- 3. Output the report
    RAISE NOTICE '--- IMPORT REPORT ---';
    RAISE NOTICE 'Total Rows Read: %', v_total_rows;
    RAISE NOTICE 'Rows Loaded: %', v_loaded_rows;
    RAISE NOTICE 'Rows Rejected: %', v_rejected_rows;
    RAISE NOTICE '---------------------';
END;
$$ LANGUAGE plpgsql;