CREATE TABLE stg_shortage_ext (
    record_id                   VARCHAR2(100),
    generic_name                VARCHAR2(1000),
    proprietary_name            VARCHAR2(1000),
    company_name                VARCHAR2(1000),
    package_ndc                 VARCHAR2(100),
    presentation                VARCHAR2(4000),
    dosage_form                 VARCHAR2(500),
    strength                    VARCHAR2(2000),
    therapeutic_categories      VARCHAR2(2000),
    status                      VARCHAR2(200),
    status_normalized           VARCHAR2(50),
    availability                VARCHAR2(1000),
    availability_normalized     VARCHAR2(50),
    shortage_reason             VARCHAR2(4000),
    shortage_reason_category    VARCHAR2(200),
    update_type                 VARCHAR2(100),
    initial_posting_date        VARCHAR2(50),
    update_date                 VARCHAR2(50),
    change_date                 VARCHAR2(50),
    discontinued_date           VARCHAR2(50),
    days_since_initial_posting  VARCHAR2(30),
    days_from_initial_to_update VARCHAR2(30),
    is_current_shortage         VARCHAR2(10),
    is_resolved                 VARCHAR2(10),
    is_discontinued             VARCHAR2(10),
    contact_info                VARCHAR2(4000),
    related_info                VARCHAR2(4000),
    related_info_link           VARCHAR2(1000),
    resolved_note               VARCHAR2(4000),
    openfda_brand_names         VARCHAR2(4000),
    openfda_generic_names       VARCHAR2(4000),
    openfda_manufacturer_names  VARCHAR2(4000),
    openfda_product_ndcs        VARCHAR2(4000),
    openfda_package_ndcs        VARCHAR2(4000),
    openfda_application_numbers VARCHAR2(4000),
    openfda_routes              VARCHAR2(2000),
    openfda_substances          VARCHAR2(4000),
    openfda_rxcuis              VARCHAR2(4000),
    openfda_pharm_class_epc     VARCHAR2(4000),
    openfda_pharm_class_moa     VARCHAR2(4000),
    openfda_pharm_class_cs      VARCHAR2(4000),
    openfda_pharm_class_pe      VARCHAR2(4000),
    openfda_nui                 VARCHAR2(4000),
    openfda_spl_set_ids         VARCHAR2(4000),
    openfda_unii                VARCHAR2(4000),
    source_last_updated         VARCHAR2(50),
    source_endpoint             VARCHAR2(1000)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        BADFILE data_dir:'shortage_bad.txt'
        LOGFILE data_dir:'shortage_log.txt'
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('fda_drug_shortages.csv')
)
REJECT LIMIT UNLIMITED;

SELECT COUNT(*) FROM stg_shortage_ext;
SELECT status_normalized, COUNT(*) AS how_many
FROM stg_shortage_ext GROUP BY status_normalized ORDER BY 2 DESC;
SELECT generic_name, status_normalized, initial_posting_date, shortage_reason_category
FROM stg_shortage_ext FETCH FIRST 5 ROWS ONLY;