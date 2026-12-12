DROP TABLE ext_gbif_raw;

CREATE TABLE ext_gbif_raw (
  gbif_id                       VARCHAR2(30),
  dataset_key                   VARCHAR2(40),
  occurrence_id                 VARCHAR2(1000),
  kingdom                       VARCHAR2(255),
  phylum                        VARCHAR2(255),
  class_name                    VARCHAR2(255),
  order_name                    VARCHAR2(255),
  family                        VARCHAR2(255),
  genus                         VARCHAR2(255),
  species                       VARCHAR2(500),
  infraspecific_epithet         VARCHAR2(255),
  taxon_rank                    VARCHAR2(50),
  scientific_name               VARCHAR2(1000),
  verbatim_scientific_name      VARCHAR2(1000),
  verbatim_sci_name_authorship  VARCHAR2(500),
  country_code                  VARCHAR2(10),
  locality                      VARCHAR2(4000),
  state_province                VARCHAR2(500),
  occurrence_status             VARCHAR2(50),
  individual_count              VARCHAR2(50),
  publishing_org_key            VARCHAR2(40),
  decimal_latitude              VARCHAR2(50),
  decimal_longitude             VARCHAR2(50),
  coordinate_uncertainty_m      VARCHAR2(50),
  coordinate_precision          VARCHAR2(50),
  elevation                     VARCHAR2(50),
  elevation_accuracy            VARCHAR2(50),
  depth                         VARCHAR2(50),
  depth_accuracy                VARCHAR2(50),
  event_date                    VARCHAR2(100),
  event_day                     VARCHAR2(10),
  event_month                   VARCHAR2(10),
  event_year                    VARCHAR2(10),
  taxon_key                     VARCHAR2(30),
  species_key                   VARCHAR2(30),
  basis_of_record               VARCHAR2(50),
  institution_code              VARCHAR2(255),
  collection_code               VARCHAR2(255),
  catalog_number                VARCHAR2(500),
  record_number                 VARCHAR2(500),
  identified_by                 VARCHAR2(1000),
  date_identified               VARCHAR2(100),
  license                       VARCHAR2(100),
  rights_holder                 VARCHAR2(1000),
  recorded_by                   VARCHAR2(4000),
  type_status                   VARCHAR2(500),
  establishment_means           VARCHAR2(100),
  last_interpreted              VARCHAR2(100),
  media_type                    VARCHAR2(4000),   -- changed
  issue                         VARCHAR2(2000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY raw_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0X'0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    FIELDS TERMINATED BY 0X'09'
    MISSING FIELD VALUES ARE NULL
    (
      gbif_id CHAR(30), dataset_key CHAR(40), occurrence_id CHAR(1000),
      kingdom CHAR(255), phylum CHAR(255), class_name CHAR(255),
      order_name CHAR(255), family CHAR(255), genus CHAR(255),
      species CHAR(500), infraspecific_epithet CHAR(255), taxon_rank CHAR(50),
      scientific_name CHAR(1000), verbatim_scientific_name CHAR(1000),
      verbatim_sci_name_authorship CHAR(500), country_code CHAR(10),
      locality CHAR(4000), state_province CHAR(500), occurrence_status CHAR(50),
      individual_count CHAR(50), publishing_org_key CHAR(40),
      decimal_latitude CHAR(50), decimal_longitude CHAR(50),
      coordinate_uncertainty_m CHAR(50), coordinate_precision CHAR(50),
      elevation CHAR(50), elevation_accuracy CHAR(50), depth CHAR(50),
      depth_accuracy CHAR(50), event_date CHAR(100), event_day CHAR(10),
      event_month CHAR(10), event_year CHAR(10), taxon_key CHAR(30),
      species_key CHAR(30), basis_of_record CHAR(50), institution_code CHAR(255),
      collection_code CHAR(255), catalog_number CHAR(500), record_number CHAR(500),
      identified_by CHAR(1000), date_identified CHAR(100), license CHAR(100),
      rights_holder CHAR(1000), recorded_by CHAR(4000), type_status CHAR(500),
      establishment_means CHAR(100), last_interpreted CHAR(100),
      media_type CHAR(4000), issue CHAR(2000)   -- changed
    )
  )
  LOCATION ('RWST.csv')
)
REJECT LIMIT UNLIMITED;


CREATE USER wildlife_owner IDENTIFIED BY "system"
DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;

ALTER USER wildlife_owner IDENTIFIED BY "system";

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
CREATE PROCEDURE, CREATE TRIGGER TO wildlife_owner;

CREATE OR REPLACE DIRECTORY raw_dir AS 'C:\rwanda-wildlife-tracker\raw';


GRANT READ, WRITE ON DIRECTORY raw_dir TO wildlife_owner;











 # Data problems found (staging table stg_gbif_raw, 432,793 rows)

| Problem | Rows | Decision | Reason |
| --- | --- | --- | --- |
| Duplicate gbif_id | 0 | None needed | All IDs unique |
| Missing species (incl. records identified only above species) | 15,975 | Reject (NO_SPECIES) | Questions are about species; rows kept in rejected_rows |
| Missing coordinates | 22,187 | Reject (NO_COORDINATES) | The system is about where species are seen |
| Coordinates not numeric | 0 | None needed | All valid numbers |
| Coordinates outside Rwanda bounding box | 805 | Reject (OUTSIDE_RWANDA), simple box rule | 724 sit on 10 repeated coarse points outside Rwanda; only 6 have a Rwandan province and stay in rejected_rows for review; widening the box would admit wrong points |
| Missing event date | 12,973 | Reject (NO_EVENT_DATE) | Cannot answer when or forecast |
| Event date has time | 16,055 | Keep, store date part | Exact days |
| Event date year only | 6,271 | Keep, date_precision YEAR | Usable but not for month questions |
| Event date year and month only | 4,784 | Keep, date_precision MONTH | Usable for month questions |
| Event date is a range (both formats) | 2,907 | Keep, date_precision RANGE | Not errors, just ranges |
| Implausible early years (1627, 1645) | 2 | Reject (IMPLAUSIBLE_YEAR), before 1800 | Almost certainly errors; 1899 is plausible and kept |
| Future dates | 0 | None needed now | Rule still enforced when new sightings are logged |
| Individual count missing | 93,660 | Keep, flag COUNT_MISSING | Many sightings only record presence |
| Individual count not numeric | 0 | None needed | All valid numbers |
| Individual count zero or negative | 8 | Reject (COUNT_NOT_POSITIVE) | Contradicts occurrence_status DETECTED |
| Individual count over 1,000 (max 5,000) | 5 | Keep, flag COUNT_LARGE | Look like real flocks or specimen lots |
| Museum specimens, samples, citations | 56,789 | Keep, store basis_of_record | Views and forecast use observations only |
| Duplicate sightings (same species, place, date, observer, dataset, catalog number, count) | 1,452 extra rows in 693 groups | Reject extras, keep lowest gbif_id (DUPLICATE_SIGHTING) | The loose rule (12,723 rows) mostly matched separate specimens; copies across two datasets are not caught |
| Species name spelling variants / padded spaces | 0 | None needed | 4,028 names match 4,028 species keys |
| occurrence_status values | 432,793 all DETECTED | None needed | No absence records |
| Units (elevation, depth, coordinate uncertainty) | not profiled | None planned | Believed to be metres per the GBIF standard; not verified in this file |

Note: a row can fail several rules, so the number of rejected rows will be smaller than the sum of the rejection counts.