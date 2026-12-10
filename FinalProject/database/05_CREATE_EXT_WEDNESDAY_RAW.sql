
-- ============================================================
-- NTAIMS - Create Wednesday Raw External Table
-- Purpose: Read the original CIC-IDS2017 Wednesday CSV file
-- Connection: Execute using NTAIMS, NOT SYS
-- ============================================================

-- STEP 1: Remove the previous external table if it exists.
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE EXT_WEDNESDAY_RAW';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN
            RAISE;
        END IF;
END;
/

-- STEP 2: Create the external table.
-- The original CSV contains 79 columns.
-- All columns are VARCHAR2 so validation happens during ETL.
-- The file uses LF (0A) line endings.

CREATE TABLE EXT_WEDNESDAY_RAW
(
    destination_port                  VARCHAR2(4000),
    flow_duration                     VARCHAR2(4000),
    total_fwd_packets                 VARCHAR2(4000),
    total_backward_packets            VARCHAR2(4000),
    total_length_of_fwd_packets       VARCHAR2(4000),
    total_length_of_bwd_packets       VARCHAR2(4000),
    fwd_packet_length_max             VARCHAR2(4000),
    fwd_packet_length_min             VARCHAR2(4000),
    fwd_packet_length_mean            VARCHAR2(4000),
    fwd_packet_length_std             VARCHAR2(4000),
    bwd_packet_length_max             VARCHAR2(4000),
    bwd_packet_length_min             VARCHAR2(4000),
    bwd_packet_length_mean            VARCHAR2(4000),
    bwd_packet_length_std             VARCHAR2(4000),
    flow_bytes_per_s                  VARCHAR2(4000),
    flow_packets_per_s                VARCHAR2(4000),
    flow_iat_mean                     VARCHAR2(4000),
    flow_iat_std                      VARCHAR2(4000),
    flow_iat_max                      VARCHAR2(4000),
    flow_iat_min                      VARCHAR2(4000),
    fwd_iat_total                     VARCHAR2(4000),
    fwd_iat_mean                      VARCHAR2(4000),
    fwd_iat_std                       VARCHAR2(4000),
    fwd_iat_max                       VARCHAR2(4000),
    fwd_iat_min                       VARCHAR2(4000),
    bwd_iat_total                     VARCHAR2(4000),
    bwd_iat_mean                      VARCHAR2(4000),
    bwd_iat_std                       VARCHAR2(4000),
    bwd_iat_max                       VARCHAR2(4000),
    bwd_iat_min                       VARCHAR2(4000),
    fwd_psh_flags                     VARCHAR2(4000),
    bwd_psh_flags                     VARCHAR2(4000),
    fwd_urg_flags                     VARCHAR2(4000),
    bwd_urg_flags                     VARCHAR2(4000),
    fwd_header_length                 VARCHAR2(4000),
    bwd_header_length                 VARCHAR2(4000),
    fwd_packets_per_s                 VARCHAR2(4000),
    bwd_packets_per_s                 VARCHAR2(4000),
    min_packet_length                 VARCHAR2(4000),
    max_packet_length                 VARCHAR2(4000),
    packet_length_mean                VARCHAR2(4000),
    packet_length_std                 VARCHAR2(4000),
    packet_length_variance             VARCHAR2(4000),
    fin_flag_count                    VARCHAR2(4000),
    syn_flag_count                    VARCHAR2(4000),
    rst_flag_count                    VARCHAR2(4000),
    psh_flag_count                    VARCHAR2(4000),
    ack_flag_count                    VARCHAR2(4000),
    urg_flag_count                    VARCHAR2(4000),
    cwe_flag_count                    VARCHAR2(4000),
    ece_flag_count                    VARCHAR2(4000),
    down_up_ratio                     VARCHAR2(4000),
    average_packet_size               VARCHAR2(4000),
    avg_fwd_segment_size              VARCHAR2(4000),
    avg_bwd_segment_size              VARCHAR2(4000),
    fwd_header_length_duplicate_raw   VARCHAR2(4000),
    fwd_avg_bytes_bulk                VARCHAR2(4000),
    fwd_avg_packets_bulk              VARCHAR2(4000),
    fwd_avg_bulk_rate                 VARCHAR2(4000),
    bwd_avg_bytes_bulk                VARCHAR2(4000),
    bwd_avg_packets_bulk              VARCHAR2(4000),
    bwd_avg_bulk_rate                 VARCHAR2(4000),
    subflow_fwd_packets               VARCHAR2(4000),
    subflow_fwd_bytes                 VARCHAR2(4000),
    subflow_bwd_packets               VARCHAR2(4000),
    subflow_bwd_bytes                 VARCHAR2(4000),
    init_win_bytes_forward            VARCHAR2(4000),
    init_win_bytes_backward           VARCHAR2(4000),
    act_data_pkt_fwd                  VARCHAR2(4000),
    min_seg_size_forward              VARCHAR2(4000),
    active_mean                       VARCHAR2(4000),
    active_std                        VARCHAR2(4000),
    active_max                        VARCHAR2(4000),
    active_min                        VARCHAR2(4000),
    idle_mean                         VARCHAR2(4000),
    idle_std                          VARCHAR2(4000),
    idle_max                          VARCHAR2(4000),
    idle_min                          VARCHAR2(4000),
    label                             VARCHAR2(4000)
)
ORGANIZATION EXTERNAL
(
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY NTAIMS_RAW_DIR
    ACCESS PARAMETERS
    (
        RECORDS DELIMITED BY 0x'0A'
        SKIP 1
        NOBADFILE
        NODISCARDFILE
        NOLOGFILE
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('Wednesday-workingHours.pcap_ISCX.csv')
)
REJECT LIMIT UNLIMITED;

-- STEP 3: Confirm external table metadata.
SELECT
    table_name,
    type_name,
    default_directory_name,
    reject_limit
FROM user_external_tables
WHERE table_name = 'EXT_WEDNESDAY_RAW';

-- STEP 4: Test reading the original CSV.
SELECT COUNT(*) AS total_raw_records
FROM EXT_WEDNESDAY_RAW;

-- STEP 5: Preview five records.
SELECT *
FROM EXT_WEDNESDAY_RAW
WHERE ROWNUM <= 5;
