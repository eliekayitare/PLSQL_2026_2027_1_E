CREATE TABLE farmer_pseudonyms (
    farmer_id    NUMBER PRIMARY KEY REFERENCES farmers(farmer_id),
    pseudonym_id RAW(16) DEFAULT SYS_GUID() NOT NULL UNIQUE,
    created_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

INSERT INTO farmer_pseudonyms (farmer_id)
SELECT f.farmer_id
FROM farmers f
WHERE NOT EXISTS (
    SELECT 1
    FROM farmer_pseudonyms fp
    WHERE fp.farmer_id = f.farmer_id
);

CREATE TABLE harvest_seasons (
    season_code       VARCHAR2(20) PRIMARY KEY,
    season_start_date DATE NOT NULL,
    season_end_date   DATE NOT NULL,
    CONSTRAINT uq_harvest_season_start UNIQUE (season_start_date),
    CONSTRAINT chk_harvest_season_dates
        CHECK (season_end_date > season_start_date)
);

ALTER TABLE harvests
    ADD (season_code VARCHAR2(20));

ALTER TABLE harvests
    ADD CONSTRAINT fk_harvests_season
    FOREIGN KEY (season_code)
    REFERENCES harvest_seasons(season_code);

ALTER TABLE harvests
    MODIFY (season_code NOT NULL);
