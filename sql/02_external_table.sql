-- 02_external_table.sql
-- PART A: run in the wildlife_system connection (SYSTEM, in XEPDB1)
SHOW CON_NAME
CREATE OR REPLACE DIRECTORY wildlife_dir AS 'C:\wildlife_data';
GRANT READ, WRITE ON DIRECTORY wildlife_dir TO wildlife;

-- PART B: run in the wildlife connection
CREATE TABLE ext_strikes (
    index_nr               VARCHAR2(100),
    incident_date          VARCHAR2(100),
    incident_month         VARCHAR2(100),
    incident_year          VARCHAR2(100),
    incident_time          VARCHAR2(100),
    time_of_day            VARCHAR2(100),
    airport_id             VARCHAR2(100),
    airport                VARCHAR2(100),
    state                  VARCHAR2(100),
    faaregion              VARCHAR2(100),
    runway                 VARCHAR2(100),
    opid                   VARCHAR2(100),
    operator               VARCHAR2(100),
    aircraft               VARCHAR2(100),
    ac_class               VARCHAR2(100),
    ac_mass                VARCHAR2(100),
    type_eng               VARCHAR2(100),
    num_engs               VARCHAR2(100),
    phase_of_flight        VARCHAR2(100),
    height                 VARCHAR2(100),
    speed                  VARCHAR2(100),
    distance               VARCHAR2(100),
    sky                    VARCHAR2(100),
    precipitation          VARCHAR2(100),
    species_id             VARCHAR2(100),
    species                VARCHAR2(100),
    bird_size              VARCHAR2(100),
    num_seen               VARCHAR2(100),
    num_struck             VARCHAR2(100),
    warned                 VARCHAR2(100),
    indicated_damage       VARCHAR2(100),
    damage_level           VARCHAR2(100),
    effect                 VARCHAR2(100),
    cost_repairs           VARCHAR2(100),
    cost_other             VARCHAR2(100),
    nr_injuries            VARCHAR2(100),
    nr_fatalities          VARCHAR2(100),
    source                 VARCHAR2(100),
    lupdate                VARCHAR2(100),
    ingested_other         VARCHAR2(100),
    str_rad                VARCHAR2(100),
    dam_rad                VARCHAR2(100),
    str_windshld           VARCHAR2(100),
    dam_windshld           VARCHAR2(100),
    str_nose               VARCHAR2(100),
    dam_nose               VARCHAR2(100),
    str_eng1               VARCHAR2(100),
    dam_eng1               VARCHAR2(100),
    ing_eng1               VARCHAR2(100),
    str_eng2               VARCHAR2(100),
    dam_eng2               VARCHAR2(100),
    ing_eng2               VARCHAR2(100),
    str_eng3               VARCHAR2(100),
    dam_eng3               VARCHAR2(100),
    ing_eng3               VARCHAR2(100),
    str_eng4               VARCHAR2(100),
    dam_eng4               VARCHAR2(100),
    ing_eng4               VARCHAR2(100),
    str_prop               VARCHAR2(100),
    dam_prop               VARCHAR2(100),
    str_wing_rot           VARCHAR2(100),
    dam_wing_rot           VARCHAR2(100),
    str_fuse               VARCHAR2(100),
    dam_fuse               VARCHAR2(100),
    str_lg                 VARCHAR2(100),
    dam_lg                 VARCHAR2(100),
    str_tail               VARCHAR2(100),
    dam_tail               VARCHAR2(100),
    str_lghts              VARCHAR2(100),
    dam_lghts              VARCHAR2(100),
    str_other              VARCHAR2(100),
    dam_other              VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY wildlife_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY 0x'0A'
        CHARACTERSET AL32UTF8
        SKIP 1
        BADFILE wildlife_dir:'ext_strikes.bad'
        LOGFILE wildlife_dir:'ext_strikes.log'
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('wildlife_strikes.csv')
)
REJECT LIMIT UNLIMITED;

-- Test: should return 362423
SELECT COUNT(*) FROM ext_strikes;

-- Look at a few raw rows
SELECT index_nr, incident_date, airport_id, species, height, damage_level
FROM ext_strikes FETCH FIRST 5 ROWS ONLY;
