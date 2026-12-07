-- SERVICE_ACCESS: how far each household is from each basic service (EICV7 S5F).
CREATE TABLE service_access (
  access_id           NUMBER GENERATED ALWAYS AS IDENTITY
                      CONSTRAINT pk_service_access PRIMARY KEY,
  household_id        NUMBER       NOT NULL CONSTRAINT fk_service_access_household REFERENCES household,
  service_category_id NUMBER       NOT NULL CONSTRAINT fk_service_access_category REFERENCES service_category,
  minutes_to_service  NUMBER(5)    CONSTRAINT chk_service_access_min CHECK (minutes_to_service >= 0),
  distance_km         NUMBER(6,2)  CONSTRAINT chk_service_access_km CHECK (distance_km >= 0),
  use_frequency       NUMBER(1)    CONSTRAINT chk_service_access_freq CHECK (use_frequency BETWEEN 1 AND 5),
  satisfied           CHAR(1)      CONSTRAINT chk_service_access_sat CHECK (satisfied IN ('Y','N')),
  CONSTRAINT uq_service_access UNIQUE (household_id, service_category_id)
);
CREATE INDEX ix_service_access_category ON service_access (service_category_id);
COMMENT ON TABLE service_access IS 'Time and distance from each household to each basic service';
