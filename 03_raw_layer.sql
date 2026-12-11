-- External table over earthquakes_all.csv (run as EQ_APP).
-- All columns are VARCHAR2 so malformed rows don't fail at read time.

CREATE TABLE stg_eq_ext (
    time_str          VARCHAR2(100),
    latitude          VARCHAR2(100),
    longitude         VARCHAR2(100),
    depth             VARCHAR2(100),
    mag               VARCHAR2(100),
    mag_type          VARCHAR2(100),
    nst               VARCHAR2(100),
    gap               VARCHAR2(100),
    dmin              VARCHAR2(100),
    rms               VARCHAR2(100),
    net               VARCHAR2(100),
    event_id          VARCHAR2(100),
    updated_str       VARCHAR2(100),
    place             VARCHAR2(400),
    event_type        VARCHAR2(100),
    horizontal_error  VARCHAR2(100),
    depth_error       VARCHAR2(100),
    mag_error         VARCHAR2(100),
    mag_nst           VARCHAR2(100),
    status            VARCHAR2(100),
    location_source   VARCHAR2(100),
    mag_source        VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY eq_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY 0x'0A'
        CHARACTERSET AL32UTF8
        SKIP 1
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            time_str CHAR(100), latitude CHAR(100), longitude CHAR(100),
            depth CHAR(100), mag CHAR(100), mag_type CHAR(100),
            nst CHAR(100), gap CHAR(100), dmin CHAR(100), rms CHAR(100),
            net CHAR(100), event_id CHAR(100), updated_str CHAR(100),
            place CHAR(400), event_type CHAR(100),
            horizontal_error CHAR(100), depth_error CHAR(100),
            mag_error CHAR(100), mag_nst CHAR(100), status CHAR(100),
            location_source CHAR(100), mag_source CHAR(100)
        )
    )
    LOCATION ('earthquakes_all.csv')
)
REJECT LIMIT UNLIMITED;

-- Quick check:
-- SELECT COUNT(*) FROM stg_eq_ext;
-- Unparseable lines are written to a .bad file in eq_dir.
