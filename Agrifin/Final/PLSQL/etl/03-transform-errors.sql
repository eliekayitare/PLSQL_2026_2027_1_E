-- Additive, rerunnable table for source rows that fail Python ETL validation.
DECLARE
    l_table_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO l_table_count
    FROM user_tables
    WHERE table_name = 'WFP_TRANSFORM_ERRORS';

    IF l_table_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE wfp_transform_errors (
                source_type VARCHAR2(10) NOT NULL,
                source_file_name VARCHAR2(255) NOT NULL,
                source_file_hash CHAR(64) NOT NULL,
                source_row_id NUMBER NOT NULL,
                error_reason VARCHAR2(500) NOT NULL,
                logged_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT pk_wfp_transform_errors PRIMARY KEY (
                    source_type,
                    source_file_name,
                    source_file_hash,
                    source_row_id
                ),
                CONSTRAINT chk_wfp_transform_error_type
                    CHECK (source_type IN ('PRICE', 'MARKET'))
            )
        ]';
    END IF;
END;
/
