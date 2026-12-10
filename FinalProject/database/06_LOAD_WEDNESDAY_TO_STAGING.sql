
-- ============================================================
-- NTAIMS - Wednesday raw data loading into staging
-- Dataset: CIC-IDS2017
-- Source: Wednesday-workingHours.pcap_ISCX.csv
-- Expected source rows: 692,703
--
-- Run as: NTAIMS
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_dataset_id       NUMBER := 1;
    v_file_name        VARCHAR2(255) :=
        'Wednesday-workingHours.pcap_ISCX.csv';

    v_expected_rows    NUMBER := 692703;
    v_source_rows      NUMBER;
    v_inserted_rows    NUMBER;
    v_existing_batches NUMBER;
    v_existing_staging NUMBER;
    v_batch_id         NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Starting Wednesday data loading...');

    -- 1. Confirm the source file contains the expected rows.
    SELECT COUNT(*)
    INTO v_source_rows
    FROM EXT_WEDNESDAY_RAW;

    IF v_source_rows <> v_expected_rows THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Source row count mismatch. Expected '
            || v_expected_rows || ', found ' || v_source_rows
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Source verified: ' || v_source_rows || ' rows.'
    );

    -- 2. Prevent importing this file twice.
    SELECT COUNT(*)
    INTO v_existing_batches
    FROM IMPORT_BATCHES
    WHERE DATASET_ID = v_dataset_id
      AND FILE_NAME = v_file_name;

    IF v_existing_batches > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'This Wednesday file already has an import batch.'
        );
    END IF;

    -- 3. Make sure staging is empty for this first import.
    SELECT COUNT(*)
    INTO v_existing_staging
    FROM STAGING_TRAFFIC;

    IF v_existing_staging > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'STAGING_TRAFFIC is not empty. Stop and investigate first.'
        );
    END IF;

    -- 4. Create the import batch.
    -- BATCH_ID is generated automatically by Oracle.
    INSERT INTO IMPORT_BATCHES
    (
        DATASET_ID,
        FILE_NAME,
        IMPORT_DATE,
        TOTAL_ROWS,
        ACCEPTED_ROWS,
        REJECTED_ROWS,
        BATCH_STATUS
    )
    VALUES
    (
        v_dataset_id,
        v_file_name,
        SYSTIMESTAMP,
        0,
        0,
        0,
        'CREATED'
    )
    RETURNING BATCH_ID INTO v_batch_id;

    DBMS_OUTPUT.PUT_LINE(
        'Import batch created. Batch ID: ' || v_batch_id
    );

    -- 5. Change the batch status to LOADING.
    UPDATE IMPORT_BATCHES
    SET BATCH_STATUS = 'LOADING'
    WHERE BATCH_ID = v_batch_id;

    -- 6. Copy raw records into staging.
    -- All raw values remain VARCHAR2 for later validation.
    -- Oracle generates STAGING_ID automatically.
    INSERT INTO STAGING_TRAFFIC
    (
        BATCH_ID,
        SOURCE_ROW_NUMBER,

        DESTINATION_PORT,
        FLOW_DURATION,
        TOTAL_FWD_PACKETS,
        TOTAL_BACKWARD_PACKETS,
        TOTAL_LENGTH_OF_FWD_PACKETS,
        TOTAL_LENGTH_OF_BWD_PACKETS,

        FWD_PACKET_LENGTH_MAX,
        FWD_PACKET_LENGTH_MIN,
        FWD_PACKET_LENGTH_MEAN,
        FWD_PACKET_LENGTH_STD,

        BWD_PACKET_LENGTH_MAX,
        BWD_PACKET_LENGTH_MIN,
        BWD_PACKET_LENGTH_MEAN,
        BWD_PACKET_LENGTH_STD,

        FLOW_BYTES_PER_S,
        FLOW_PACKETS_PER_S,

        FLOW_IAT_MEAN,
        FLOW_IAT_STD,
        FLOW_IAT_MAX,
        FLOW_IAT_MIN,

        FWD_IAT_TOTAL,
        FWD_IAT_MEAN,
        FWD_IAT_STD,
        FWD_IAT_MAX,
        FWD_IAT_MIN,

        BWD_IAT_TOTAL,
        BWD_IAT_MEAN,
        BWD_IAT_STD,
        BWD_IAT_MAX,
        BWD_IAT_MIN,

        FWD_PSH_FLAGS,
        BWD_PSH_FLAGS,
        FWD_URG_FLAGS,
        BWD_URG_FLAGS,

        FWD_HEADER_LENGTH,
        BWD_HEADER_LENGTH,

        FWD_PACKETS_PER_S,
        BWD_PACKETS_PER_S,

        MIN_PACKET_LENGTH,
        MAX_PACKET_LENGTH,
        PACKET_LENGTH_MEAN,
        PACKET_LENGTH_STD,
        PACKET_LENGTH_VARIANCE,

        FIN_FLAG_COUNT,
        SYN_FLAG_COUNT,
        RST_FLAG_COUNT,
        PSH_FLAG_COUNT,
        ACK_FLAG_COUNT,
        URG_FLAG_COUNT,
        CWE_FLAG_COUNT,
        ECE_FLAG_COUNT,

        DOWN_UP_RATIO,
        AVERAGE_PACKET_SIZE,
        AVG_FWD_SEGMENT_SIZE,
        AVG_BWD_SEGMENT_SIZE,

        FWD_AVG_BYTES_BULK,
        FWD_AVG_PACKETS_BULK,
        FWD_AVG_BULK_RATE,
        BWD_AVG_BYTES_BULK,
        BWD_AVG_PACKETS_BULK,
        BWD_AVG_BULK_RATE,

        SUBFLOW_FWD_PACKETS,
        SUBFLOW_FWD_BYTES,
        SUBFLOW_BWD_PACKETS,
        SUBFLOW_BWD_BYTES,

        INIT_WIN_BYTES_FORWARD,
        INIT_WIN_BYTES_BACKWARD,
        ACT_DATA_PKT_FWD,
        MIN_SEG_SIZE_FORWARD,

        ACTIVE_MEAN,
        ACTIVE_STD,
        ACTIVE_MAX,
        ACTIVE_MIN,

        IDLE_MEAN,
        IDLE_STD,
        IDLE_MAX,
        IDLE_MIN,

        ACTUAL_LABEL,
        PROCESSING_STATUS,
        REJECTION_REASON,
        STAGED_AT,

        FWD_HEADER_LENGTH_DUPLICATE_RAW
    )
    SELECT
        v_batch_id,
        ROWNUM,

        DESTINATION_PORT,
        FLOW_DURATION,
        TOTAL_FWD_PACKETS,
        TOTAL_BACKWARD_PACKETS,
        TOTAL_LENGTH_OF_FWD_PACKETS,
        TOTAL_LENGTH_OF_BWD_PACKETS,

        FWD_PACKET_LENGTH_MAX,
        FWD_PACKET_LENGTH_MIN,
        FWD_PACKET_LENGTH_MEAN,
        FWD_PACKET_LENGTH_STD,

        BWD_PACKET_LENGTH_MAX,
        BWD_PACKET_LENGTH_MIN,
        BWD_PACKET_LENGTH_MEAN,
        BWD_PACKET_LENGTH_STD,

        FLOW_BYTES_PER_S,
        FLOW_PACKETS_PER_S,

        FLOW_IAT_MEAN,
        FLOW_IAT_STD,
        FLOW_IAT_MAX,
        FLOW_IAT_MIN,

        FWD_IAT_TOTAL,
        FWD_IAT_MEAN,
        FWD_IAT_STD,
        FWD_IAT_MAX,
        FWD_IAT_MIN,

        BWD_IAT_TOTAL,
        BWD_IAT_MEAN,
        BWD_IAT_STD,
        BWD_IAT_MAX,
        BWD_IAT_MIN,

        FWD_PSH_FLAGS,
        BWD_PSH_FLAGS,
        FWD_URG_FLAGS,
        BWD_URG_FLAGS,

        FWD_HEADER_LENGTH,
        BWD_HEADER_LENGTH,

        FWD_PACKETS_PER_S,
        BWD_PACKETS_PER_S,

        MIN_PACKET_LENGTH,
        MAX_PACKET_LENGTH,
        PACKET_LENGTH_MEAN,
        PACKET_LENGTH_STD,
        PACKET_LENGTH_VARIANCE,

        FIN_FLAG_COUNT,
        SYN_FLAG_COUNT,
        RST_FLAG_COUNT,
        PSH_FLAG_COUNT,
        ACK_FLAG_COUNT,
        URG_FLAG_COUNT,
        CWE_FLAG_COUNT,
        ECE_FLAG_COUNT,

        DOWN_UP_RATIO,
        AVERAGE_PACKET_SIZE,
        AVG_FWD_SEGMENT_SIZE,
        AVG_BWD_SEGMENT_SIZE,

        FWD_AVG_BYTES_BULK,
        FWD_AVG_PACKETS_BULK,
        FWD_AVG_BULK_RATE,
        BWD_AVG_BYTES_BULK,
        BWD_AVG_PACKETS_BULK,
        BWD_AVG_BULK_RATE,

        SUBFLOW_FWD_PACKETS,
        SUBFLOW_FWD_BYTES,
        SUBFLOW_BWD_PACKETS,
        SUBFLOW_BWD_BYTES,

        INIT_WIN_BYTES_FORWARD,
        INIT_WIN_BYTES_BACKWARD,
        ACT_DATA_PKT_FWD,
        MIN_SEG_SIZE_FORWARD,

        ACTIVE_MEAN,
        ACTIVE_STD,
        ACTIVE_MAX,
        ACTIVE_MIN,

        IDLE_MEAN,
        IDLE_STD,
        IDLE_MAX,
        IDLE_MIN,

        TRIM(LABEL),
        'PENDING',
        NULL,
        SYSTIMESTAMP,

        FWD_HEADER_LENGTH_DUPLICATE_RAW

    FROM EXT_WEDNESDAY_RAW;

    -- 7. Capture the number of inserted rows.
    v_inserted_rows := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Rows inserted into staging: ' || v_inserted_rows
    );

    -- 8. Do not complete the batch if counts do not match.
    IF v_inserted_rows <> v_expected_rows THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Staging row count mismatch. Expected '
            || v_expected_rows || ', inserted ' || v_inserted_rows
        );
    END IF;

    -- 9. Mark the batch as ready for validation.
    UPDATE IMPORT_BATCHES
    SET TOTAL_ROWS = v_inserted_rows,
        ACCEPTED_ROWS = 0,
        REJECTED_ROWS = 0,
        BATCH_STATUS = 'VALIDATING'
    WHERE BATCH_ID = v_batch_id;

    -- 10. Commit the complete load.
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('----------------------------------');
    DBMS_OUTPUT.PUT_LINE('WEDNESDAY LOAD SUCCESSFUL');
    DBMS_OUTPUT.PUT_LINE('Batch ID: ' || v_batch_id);
    DBMS_OUTPUT.PUT_LINE('Source rows: ' || v_source_rows);
    DBMS_OUTPUT.PUT_LINE('Staged rows: ' || v_inserted_rows);
    DBMS_OUTPUT.PUT_LINE('Batch status: VALIDATING');
    DBMS_OUTPUT.PUT_LINE('----------------------------------');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE('WEDNESDAY LOAD FAILED.');
        DBMS_OUTPUT.PUT_LINE('Reason: ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(
            'Changes from this loading attempt were rolled back.'
        );

        RAISE;
END;
/
