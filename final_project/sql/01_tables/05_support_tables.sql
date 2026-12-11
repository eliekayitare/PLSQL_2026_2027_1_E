
CREATE TABLE stg_beef_ext (
    src_row_no     VARCHAR2(50),
    minute_no      VARCHAR2(50),
    temperature_c  VARCHAR2(50),
    humidity_pct   VARCHAR2(50),
    mq2            VARCHAR2(50),
    mq3            VARCHAR2(50),
    mq4            VARCHAR2(50),
    mq5            VARCHAR2(50),
    mq135          VARCHAR2(50),
    mq136          VARCHAR2(50),
    mq137          VARCHAR2(50),
    mq138          VARCHAR2(50),
    class_label    VARCHAR2(50),
    tvc            VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY coldwatch_py_data
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        BADFILE coldwatch_py_data:'stg_beef_ext.bad'
        LOGFILE coldwatch_py_data:'stg_beef_ext.log'
        FIELDS TERMINATED BY ','
        MISSING FIELD VALUES ARE NULL
        ( src_row_no CHAR(50), minute_no CHAR(50), temperature_c CHAR(50), humidity_pct CHAR(50),
          mq2 CHAR(50), mq3 CHAR(50), mq4 CHAR(50), mq5 CHAR(50),
          mq135 CHAR(50), mq136 CHAR(50), mq137 CHAR(50), mq138 CHAR(50),
          class_label CHAR(50), tvc CHAR(50) )
    )
    LOCATION ('beef_quality_4_classes.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_beef_test_ext (
    src_row_no     VARCHAR2(50),
    minute_no      VARCHAR2(50),
    temperature_c  VARCHAR2(50),
    humidity_pct   VARCHAR2(50),
    mq2            VARCHAR2(50),
    mq3            VARCHAR2(50),
    mq4            VARCHAR2(50),
    mq5            VARCHAR2(50),
    mq135          VARCHAR2(50),
    mq136          VARCHAR2(50),
    mq137          VARCHAR2(50),
    mq138          VARCHAR2(50),
    class_label    VARCHAR2(50),
    tvc            VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY coldwatch_py_data
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        BADFILE coldwatch_py_data:'stg_beef_test_ext.bad'
        LOGFILE coldwatch_py_data:'stg_beef_test_ext.log'
        FIELDS TERMINATED BY ','
        MISSING FIELD VALUES ARE NULL
        ( src_row_no CHAR(50), minute_no CHAR(50), temperature_c CHAR(50), humidity_pct CHAR(50),
          mq2 CHAR(50), mq3 CHAR(50), mq4 CHAR(50), mq5 CHAR(50),
          mq135 CHAR(50), mq136 CHAR(50), mq137 CHAR(50), mq138 CHAR(50),
          class_label CHAR(50), tvc CHAR(50) )
    )
    LOCATION ('bad_rows.csv')
)
REJECT LIMIT UNLIMITED;

CREATE TABLE stg_beef_readings (
    stg_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    load_run_id    NUMBER        NOT NULL,
    src_row_no     VARCHAR2(50),
    minute_no      VARCHAR2(50),
    temperature_c  VARCHAR2(50),
    humidity_pct   VARCHAR2(50),
    mq2            VARCHAR2(50),
    mq3            VARCHAR2(50),
    mq4            VARCHAR2(50),
    mq5            VARCHAR2(50),
    mq135          VARCHAR2(50),
    mq136          VARCHAR2(50),
    mq137          VARCHAR2(50),
    mq138          VARCHAR2(50),
    class_label    VARCHAR2(50),
    tvc            VARCHAR2(50),
    CONSTRAINT pk_stg_beef_readings PRIMARY KEY (stg_id),
    CONSTRAINT fk_stg_beef_readings_load_runs FOREIGN KEY (load_run_id) REFERENCES load_runs (load_run_id)
);

CREATE TABLE load_rejects (
    reject_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    load_run_id    NUMBER         NOT NULL,
    reason_code    VARCHAR2(20)   NOT NULL,
    reason_detail  VARCHAR2(400),
    src_row_no     VARCHAR2(50),
    raw_minute     VARCHAR2(50),
    raw_temp       VARCHAR2(50),
    raw_humidity   VARCHAR2(50),
    raw_mq2        VARCHAR2(50),
    raw_mq3        VARCHAR2(50),
    raw_mq4        VARCHAR2(50),
    raw_mq5        VARCHAR2(50),
    raw_mq135      VARCHAR2(50),
    raw_mq136      VARCHAR2(50),
    raw_mq137      VARCHAR2(50),
    raw_mq138      VARCHAR2(50),
    raw_class      VARCHAR2(50),
    raw_tvc        VARCHAR2(50),
    rejected_at    DATE           DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_load_rejects PRIMARY KEY (reject_id),
    CONSTRAINT fk_load_rejects_load_runs FOREIGN KEY (load_run_id) REFERENCES load_runs (load_run_id),
    CONSTRAINT ck_load_rejects_reason CHECK (reason_code IN ('MISSING_VALUE', 'BAD_NUMBER', 'SENSOR_READ_FAIL',
                                     'OUT_OF_RANGE', 'DUPLICATE_ROW', 'OUT_OF_SEQUENCE', 'CLASS_MISMATCH'))
);

CREATE TABLE ai_query_log (
    query_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    asked_by       NUMBER         NOT NULL,
    asked_at       DATE           DEFAULT SYSDATE NOT NULL,
    question       VARCHAR2(1000) NOT NULL,
    scope_label    VARCHAR2(20),
    generated_sql  VARCHAR2(4000),
    source_view    VARCHAR2(60),
    answer         VARCHAR2(4000),
    CONSTRAINT pk_ai_query_log PRIMARY KEY (query_id),
    CONSTRAINT fk_ai_query_log_app_users FOREIGN KEY (asked_by) REFERENCES app_users (user_id),
    CONSTRAINT ck_ai_query_log_scope CHECK (scope_label IS NULL OR
               scope_label IN ('IN_SCOPE', 'IN_SCOPE_NO_DATA', 'OFF_TOPIC', 'GREETING', 'ERROR'))
);
