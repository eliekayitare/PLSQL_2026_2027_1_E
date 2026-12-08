CREATE TABLE stg_product_ext (
    productid                  VARCHAR2(100),
    productndc                 VARCHAR2(30),
    producttypename            VARCHAR2(100),
    proprietaryname            VARCHAR2(500),
    proprietarynamesuffix      VARCHAR2(500),
    nonproprietaryname         VARCHAR2(1000),
    dosageformname             VARCHAR2(200),
    routename                  VARCHAR2(500),
    startmarketingdate         VARCHAR2(20),
    endmarketingdate           VARCHAR2(20),
    marketingcategoryname      VARCHAR2(200),
    applicationnumber          VARCHAR2(100),
    labelername                VARCHAR2(500),
    substancename              VARCHAR2(2000),
    active_numerator_strength  VARCHAR2(1000),
    active_ingred_unit         VARCHAR2(1000),
    pharm_classes              VARCHAR2(4000),
    deaschedule                VARCHAR2(20),
    ndc_exclude_flag           VARCHAR2(5),
    listing_record_certified   VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY data_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        BADFILE data_dir:'product_bad.txt'
        LOGFILE data_dir:'product_log.txt'
        FIELDS TERMINATED BY X'09'
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('product.txt')
)
REJECT LIMIT UNLIMITED;