-- ============================================================
-- CommodityIQ - Bulk rejection back-fill package
-- File: 65_proposed_bulk_collect_forall.sql
-- Author: MANZI KEVIN
-- Purpose:
--   Back-fill DATA_REJECTS for rows already marked REJECTED in
--   STG_PRICE_OBSERVATIONS but not yet represented in DATA_REJECTS.
--
-- Uses BULK COLLECT in bounded batches and FORALL for array DML.
-- Trigger TRG_AUTO_POPULATE_DATA_REJECTS handles new row-by-row
-- rejection events. This package handles existing/back-fill rows.
--
-- Run as: COMMODITY_PROJECT
-- Transaction: This package does NOT COMMIT or ROLLBACK.
-- The caller controls the transaction.
-- ============================================================

SET DEFINE OFF;

PROMPT ============================================================
PROMPT Creating DATA_QUALITY_PKG specification
PROMPT ============================================================

CREATE OR REPLACE PACKAGE DATA_QUALITY_PKG AS

    PROCEDURE PR_POPULATE_REJECTS (
        p_load_run_id    IN  DATA_LOAD_RUNS.LOAD_RUN_ID%TYPE,
        p_inserted_count OUT NUMBER
    );

END DATA_QUALITY_PKG;
/

SHOW ERRORS PACKAGE DATA_QUALITY_PKG;

PROMPT ============================================================
PROMPT Creating DATA_QUALITY_PKG body
PROMPT ============================================================

CREATE OR REPLACE PACKAGE BODY DATA_QUALITY_PKG AS

    PROCEDURE PR_POPULATE_REJECTS (
        p_load_run_id    IN  DATA_LOAD_RUNS.LOAD_RUN_ID%TYPE,
        p_inserted_count OUT NUMBER
    )
    IS
        c_batch_size CONSTANT PLS_INTEGER := 500;

        TYPE t_stage_id_tab IS TABLE OF
            STG_PRICE_OBSERVATIONS.STAGE_ID%TYPE;

        TYPE t_reason_tab IS TABLE OF
            DATA_REJECTS.REJECTION_REASON%TYPE;

        l_stage_ids       t_stage_id_tab;
        l_reasons         t_reason_tab;
        l_run_exists      PLS_INTEGER;
        l_batch_inserted  PLS_INTEGER;

        e_bulk_errors EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

        CURSOR c_rejected_rows IS
            SELECT
                s.STAGE_ID,
                NVL(
                    TRIM(s.VALIDATION_MESSAGE),
                    'Rejected during validation; no message recorded.'
                ) AS REJECTION_REASON
            FROM STG_PRICE_OBSERVATIONS s
            WHERE s.LOAD_RUN_ID = p_load_run_id
              AND s.VALIDATION_STATUS = 'REJECTED'
              AND NOT EXISTS (
                    SELECT 1
                    FROM DATA_REJECTS r
                    WHERE r.STAGE_ID = s.STAGE_ID
              )
            ORDER BY s.STAGE_ID;

    BEGIN
        p_inserted_count := 0;

        IF p_load_run_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20061,
                'Load run ID is required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_run_exists
        FROM DATA_LOAD_RUNS
        WHERE LOAD_RUN_ID = p_load_run_id;

        IF l_run_exists = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20062,
                'The requested data-load run does not exist.'
            );
        END IF;

        OPEN c_rejected_rows;

        LOOP
            FETCH c_rejected_rows
            BULK COLLECT INTO l_stage_ids, l_reasons
            LIMIT c_batch_size;

            EXIT WHEN l_stage_ids.COUNT = 0;

            BEGIN
                FORALL i IN 1 .. l_stage_ids.COUNT SAVE EXCEPTIONS
                    INSERT INTO DATA_REJECTS (
                        STAGE_ID,
                        REJECTION_REASON,
                        REJECTED_AT
                    )
                    VALUES (
                        l_stage_ids(i),
                        l_reasons(i),
                        SYSTIMESTAMP
                    );

                l_batch_inserted := SQL%ROWCOUNT;
                p_inserted_count := p_inserted_count + l_batch_inserted;

            EXCEPTION
                WHEN e_bulk_errors THEN
                    -- Count successful rows in this FORALL batch.
                    -- A duplicate key (ORA-00001) is benign: the
                    -- real-time trigger or another session may have
                    -- inserted the same STAGE_ID after the cursor read.
                    l_batch_inserted := SQL%ROWCOUNT;
                    p_inserted_count := p_inserted_count + l_batch_inserted;

                    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                        IF SQL%BULK_EXCEPTIONS(j).ERROR_CODE <> 1 THEN
                            RAISE_APPLICATION_ERROR(
                                -20063,
                                'Bulk reject insert failed for STAGE_ID '
                                || l_stage_ids(
                                    SQL%BULK_EXCEPTIONS(j).ERROR_INDEX
                                )
                                || ': '
                                || SQLERRM(
                                    -SQL%BULK_EXCEPTIONS(j).ERROR_CODE
                                )
                            );
                        END IF;
                    END LOOP;
            END;
        END LOOP;

        CLOSE c_rejected_rows;

    EXCEPTION
        WHEN OTHERS THEN
            IF c_rejected_rows%ISOPEN THEN
                CLOSE c_rejected_rows;
            END IF;
            RAISE;
    END PR_POPULATE_REJECTS;

END DATA_QUALITY_PKG;
/

SHOW ERRORS PACKAGE BODY DATA_QUALITY_PKG;

PROMPT ============================================================
PROMPT Verify package compilation
PROMPT ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'DATA_QUALITY_PKG'
  AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_TYPE;

PROMPT ============================================================
PROMPT Verify BULK COLLECT and FORALL are present in package source
PROMPT ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    TEXT
FROM USER_SOURCE
WHERE NAME = 'DATA_QUALITY_PKG'
  AND TYPE = 'PACKAGE BODY'
  AND (
      UPPER(TEXT) LIKE '%BULK COLLECT%'
      OR UPPER(TEXT) LIKE '%FORALL%'
      OR UPPER(TEXT) LIKE '%SAVE EXCEPTIONS%'
  )
ORDER BY LINE;

PROMPT ============================================================
PROMPT Script 65 completed. No data rows were changed by compilation.
PROMPT ============================================================
