WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'LECTURER' THEN
        RAISE_APPLICATION_ERROR(-20031, 'Run this migration only as LECTURER.');
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM user_tab_columns
    WHERE table_name = 'STG_WFP_PRICES'
      AND column_name = 'SOURCE_RAW_ID';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'ALTER TABLE stg_wfp_prices ADD (source_raw_id NUMBER)';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM user_tab_columns
    WHERE table_name = 'STG_WFP_PRICES'
      AND column_name = 'ETL_RUN_ID';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'ALTER TABLE stg_wfp_prices ADD (etl_run_id NUMBER)';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'AGRIFIN_ETL_RUN_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE agrifin_etl_run_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM user_tables
    WHERE table_name = 'ETL_WFP_PRICE_REJECTIONS';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE etl_wfp_price_rejections (
                rejection_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                etl_run_id      NUMBER NOT NULL,
                source_raw_id   NUMBER NOT NULL,
                price_date_raw  VARCHAR2(10),
                admin1          VARCHAR2(100),
                admin2          VARCHAR2(100),
                market          VARCHAR2(100),
                market_id       NUMBER,
                latitude        NUMBER,
                longitude       NUMBER,
                category        VARCHAR2(100),
                commodity       VARCHAR2(100),
                commodity_id    NUMBER,
                unit            VARCHAR2(20),
                priceflag       VARCHAR2(20),
                pricetype       VARCHAR2(50),
                currency        VARCHAR2(10),
                price           NUMBER,
                usdprice        NUMBER,
                reject_reason   VARCHAR2(500) NOT NULL,
                rejected_at     TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT uq_etl_wfp_rejection UNIQUE (etl_run_id, source_raw_id)
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM user_indexes
    WHERE index_name = 'IDX_ETL_WFP_REJ_RUN';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE INDEX idx_etl_wfp_rej_run ON etl_wfp_price_rejections (etl_run_id)';
    END IF;
END;
/
