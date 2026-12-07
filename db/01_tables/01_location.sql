-- LOCATION: the 5 provinces and 30 districts, coded exactly as in EICV7 Data As I will Extract
-- (province 1-5, district 11-57) so the import can join on location_code.
CREATE TABLE location (
  location_id    NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_location PRIMARY KEY,
  location_code  NUMBER(2)     NOT NULL CONSTRAINT uq_location_code UNIQUE,
  name           VARCHAR2(60)  NOT NULL,
  location_type  VARCHAR2(10)  NOT NULL
                 CONSTRAINT chk_location_type CHECK (location_type IN ('PROVINCE','DISTRICT')),
  parent_id      NUMBER        CONSTRAINT fk_location_parent REFERENCES location,
  -- a province has no parent; a district must have one
  CONSTRAINT chk_location_parent CHECK (
       (location_type = 'PROVINCE' AND parent_id IS NULL)
    OR (location_type = 'DISTRICT' AND parent_id IS NOT NULL))
);
CREATE INDEX ix_location_parent ON location (parent_id);
COMMENT ON TABLE location IS 'Provinces and districts, with the EICV7 codes';
